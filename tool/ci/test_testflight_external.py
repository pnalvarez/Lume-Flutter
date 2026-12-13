"""Tests for testflight_external.py. Run from the repo root:

    pip install -r tool/ci/requirements.txt
    python3 -m unittest discover -s tool/ci -p 'test_*.py'
"""

import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).parent))

import testflight_external as t  # noqa: E402


def build(state="VALID", encryption=False):
    return {
        "id": "b1",
        "attributes": {"processingState": state, "usesNonExemptEncryption": encryption},
    }


def detail(state, auto=False):
    return {"id": "d1", "attributes": {"externalBuildState": state, "autoNotifyEnabled": auto}}


class FakeClient:
    """Scripted App Store Connect. `states` is the sequence of external build
    states returned by successive buildBetaDetail reads (the last one repeats)."""

    def __init__(
        self,
        states=("READY_FOR_BETA_SUBMISSION",),
        groups=(),
        member_of=("g-new",),
        group_post_status=204,
        submit_status=201,
        builds=None,
        auto=False,
    ):
        self.calls = []
        self.states = list(states)
        self.groups = list(groups)
        self.member_of = list(member_of)
        self.group_post_status = group_post_status
        self.submit_status = submit_status
        self.builds = builds if builds is not None else [[build()]]
        self.auto = auto
        self.build_reads = 0
        self.refetched = build()

    def called(self, method, path):
        return any(c[:2] == (method, path) for c in self.calls)

    def request(self, method, path, **kwargs):
        return self.request_status(method, path, **kwargs)[1]

    def request_status(self, method, path, tolerate=(), **kwargs):
        self.calls.append((method, path, kwargs.get("json")))
        if path == "/apps":
            return 200, {"data": [{"id": "app1"}]}
        if path == "/builds" and method == "GET":
            batch = self.builds[min(self.build_reads, len(self.builds) - 1)]
            self.build_reads += 1
            return 200, {"data": batch}
        if path == "/builds/b1" and method == "GET":
            return 200, {"data": self.refetched}
        if path == "/betaGroups" and method == "GET":
            return 200, {"data": self.groups}
        if path == "/betaGroups" and method == "POST":
            return 201, {"data": {"id": "g-new"}}
        if path.endswith("/relationships/builds"):
            if self.group_post_status in tolerate or self.group_post_status < 400:
                return self.group_post_status, None
            raise t.AscError("group post failed")
        if path == "/builds/b1/betaGroups":
            # Apple answers 403 here: only CREATE and DELETE are allowed.
            raise t.AscError("ASC GET /builds/b1/betaGroups failed (403)")
        if path.startswith("/betaGroups/") and path.endswith("/builds") and method == "GET":
            if "filter[id]" in (kwargs.get("params") or {}):
                # What App Store Connect does: this endpoint has no id filter.
                raise t.AscError(
                    "ASC GET /betaGroups/g/builds failed (400): "
                    "The parameter 'filter[id]' can not be used with this request"
                )
            group_id = path.split("/")[2]
            return 200, {"data": [{"id": "b1"}] if group_id in self.member_of else []}
        if path == "/builds/b1/buildBetaDetail":
            state = self.states.pop(0) if len(self.states) > 1 else self.states[0]
            return 200, {"data": detail(state, self.auto)}
        if path == "/buildBetaDetails/d1":
            return 200, None
        if path == "/betaAppReviewSubmissions":
            if self.submit_status in tolerate or self.submit_status < 400:
                return self.submit_status, {"errors": ["conflict"]} if self.submit_status == 409 else None
            raise t.AscError("submit failed")
        raise AssertionError(f"unexpected {method} {path}")


class PagedGroupClient:
    """A beta group whose builds come in pages linked by `links.next`."""

    def __init__(self, pages):
        self.pages = pages
        self.calls = []

    def request(self, method, path, **kwargs):
        self.calls.append((method, path, kwargs.get("params")))
        return self.pages[path]


def run(client, groups=("External",)):
    app_id = t.find_app_id(client, "com.example")
    found = t.wait_for_valid_build(client, app_id, "2.3.2", "5", "IOS", timeout=100, poll=0)
    t.require_export_compliance(client, found)
    for name in groups:
        group_id = t.ensure_external_group(client, app_id, name)
        t.add_build_to_group(client, group_id, found["id"])
    settled = t.wait_for_settled_state(client, found["id"], timeout=100, poll=0)
    t.enable_auto_notify(client, settled)
    t.submit_for_beta_review(client, found["id"], settled)


class TestFlightExternalTest(unittest.TestCase):
    def setUp(self):
        patcher = mock.patch.object(t.time, "sleep", lambda *_: None)
        patcher.start()
        self.addCleanup(patcher.stop)

    def test_submits_a_build_that_needs_review(self):
        client = FakeClient()
        run(client)
        self.assertTrue(client.called("POST", "/betaAppReviewSubmissions"))
        self.assertTrue(client.called("PATCH", "/buildBetaDetails/d1"))

    def test_creates_a_missing_group_and_ignores_prefix_matches(self):
        client = FakeClient(groups=[{"id": "g9", "attributes": {"name": "External Beta"}}])
        run(client)
        self.assertTrue(client.called("POST", "/betaGroups"))

    def test_reuses_an_existing_group(self):
        client = FakeClient(
            groups=[{"id": "g1", "attributes": {"name": "External"}}], member_of=("g1",)
        )
        run(client)
        self.assertFalse(client.called("POST", "/betaGroups"))
        self.assertTrue(client.called("POST", "/betaGroups/g1/relationships/builds"))

    def test_waits_for_processing_before_deciding(self):
        client = FakeClient(states=("PROCESSING", "PROCESSING", "READY_FOR_BETA_SUBMISSION"))
        run(client)
        self.assertTrue(client.called("POST", "/betaAppReviewSubmissions"))

    def test_never_ending_processing_fails(self):
        client = FakeClient(states=("PROCESSING",))
        with mock.patch.object(t, "time", wraps=t.time) as fake_time:
            fake_time.time.side_effect = [0, 0, 1000, 1000, 1000]
            fake_time.sleep = lambda *_: None
            with self.assertRaises(t.AscError):
                t.wait_for_settled_state(client, "b1", timeout=100, poll=0)

    def test_already_submitted_or_approved_states_are_a_no_op(self):
        for state in t.NO_OP_STATES:
            with self.subTest(state=state):
                client = FakeClient(states=(state,))
                run(client)
                self.assertFalse(client.called("POST", "/betaAppReviewSubmissions"))

    def test_unknown_or_failed_states_fail(self):
        for state in (
            "PROCESSING_EXCEPTION",
            "MISSING_EXPORT_COMPLIANCE",
            "BETA_REJECTED",
            "EXPIRED",
            "IN_EXPORT_COMPLIANCE_REVIEW",
            "SOMETHING_NEW",
            None,
        ):
            with self.subTest(state=state):
                with self.assertRaises(t.AscError):
                    run(FakeClient(states=(state,)))

    def test_submit_conflict_is_fine_when_the_build_is_now_submitted(self):
        client = FakeClient(
            states=("READY_FOR_BETA_SUBMISSION", "IN_BETA_REVIEW"),
            submit_status=409,
        )
        run(client)

    def test_submit_conflict_fails_when_the_build_is_still_unsubmitted(self):
        client = FakeClient(states=("READY_FOR_BETA_SUBMISSION",), submit_status=409)
        with self.assertRaises(t.AscError):
            run(client)

    def test_group_conflict_is_fine_when_the_build_is_a_member(self):
        run(FakeClient(group_post_status=409, member_of=("g-new",)))

    def test_membership_is_read_without_an_id_filter(self):
        client = FakeClient()
        run(client)  # the fake raises like Apple if `filter[id]` is sent
        self.assertTrue(client.called("GET", "/betaGroups/g-new/builds"))

    def test_finds_a_build_on_a_later_page(self):
        next_url = "https://api.appstoreconnect.apple.com/v1/betaGroups/g1/builds?cursor=2"
        client = PagedGroupClient(
            {
                "/betaGroups/g1/builds": {"data": [{"id": "b0"}], "links": {"next": next_url}},
                next_url: {"data": [{"id": "b1"}], "links": {}},
            }
        )
        self.assertTrue(t.group_has_build(client, "g1", "b1"))
        # Only the first request carries the query; the next link already has it.
        self.assertEqual(client.calls[0][2], {"limit": "200"})
        self.assertIsNone(client.calls[1][2])

    def test_reports_a_build_missing_from_every_page(self):
        next_url = "https://api.appstoreconnect.apple.com/v1/betaGroups/g1/builds?cursor=2"
        client = PagedGroupClient(
            {
                "/betaGroups/g1/builds": {"data": [{"id": "b0"}], "links": {"next": next_url}},
                next_url: {"data": [{"id": "b9"}]},
            }
        )
        self.assertFalse(t.group_has_build(client, "g1", "b1"))

    def test_an_empty_group_has_no_build(self):
        client = PagedGroupClient({"/betaGroups/g1/builds": None})
        self.assertFalse(t.group_has_build(client, "g1", "b1"))

    def test_group_conflict_fails_when_the_build_is_not_a_member(self):
        with self.assertRaises(t.AscError):
            run(FakeClient(group_post_status=409, member_of=()))

    def test_missing_export_compliance_fails_and_declares_nothing(self):
        client = FakeClient(builds=[[build(encryption=None)]])
        client.refetched = build(encryption=None)
        with self.assertRaises(t.AscError) as caught:
            run(client)
        self.assertIn("ITSAppUsesNonExemptEncryption", str(caught.exception))
        self.assertFalse(client.called("PATCH", "/builds/b1"))

    def test_export_compliance_that_shows_up_late_is_accepted(self):
        client = FakeClient()  # re-reading the build returns the answer
        t.require_export_compliance(client, build(encryption=None))
        self.assertTrue(client.called("GET", "/builds/b1"))

    def test_invalid_build_fails(self):
        client = FakeClient(builds=[[build(state="INVALID")]])
        with self.assertRaises(t.AscError):
            run(client)

    def test_waits_for_the_build_to_become_valid(self):
        client = FakeClient(builds=[[build(state="PROCESSING")], [build()]])
        run(client)
        self.assertEqual(client.build_reads, 2)

    def test_reads_the_marketing_version(self):
        path = Path(__file__).parent / "_pubspec_for_test.yaml"
        path.write_text("name: lume\nversion: 2.3.2+7\n", encoding="utf-8")
        self.addCleanup(path.unlink)
        self.assertEqual(t.marketing_version(path), "2.3.2")


if __name__ == "__main__":
    unittest.main()
