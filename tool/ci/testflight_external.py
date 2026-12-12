#!/usr/bin/env python3
"""Share an uploaded TestFlight build with external testers.

Waits for App Store Connect to finish processing the build, adds it to the
external beta group(s), turns on tester notifications and submits the build
for Beta App Review when Apple still needs to review it. Builds of a version
that Apple already approved skip the review and reach testers right away.

Run from the repository root (it reads the marketing version from
pubspec.yaml). Configuration comes from the environment:

  APP_STORE_CONNECT_API_KEY_ID, APP_STORE_CONNECT_ISSUER_ID,
  APP_STORE_CONNECT_API_PRIVATE_KEY   App Store Connect API key (.p8 contents)
  BUNDLE_ID                           e.g. com.lume.learning.app
  PLATFORM                            IOS or MAC_OS
  BUILD_NUMBER                        CFBundleVersion that was just uploaded
  EXTERNAL_GROUPS                     comma-separated external group names
"""

import os
import re
import sys
import time
from pathlib import Path

import jwt
import requests

BASE_URL = "https://api.appstoreconnect.apple.com/v1"
PROCESSING_TIMEOUT_SECONDS = 45 * 60
POLL_SECONDS = 30
RETRIES = 5


class AscError(SystemExit):
    pass


class AscClient:
    def __init__(self, key_id: str, issuer_id: str, private_key: str) -> None:
        self._key_id = key_id
        self._issuer_id = issuer_id
        self._private_key = private_key
        self._session = requests.Session()

    def _token(self) -> str:
        return jwt.encode(
            {
                "iss": self._issuer_id,
                "exp": int(time.time()) + 1200,
                "aud": "appstoreconnect-v1",
            },
            self._private_key,
            algorithm="ES256",
            headers={"kid": self._key_id, "typ": "JWT"},
        )

    def request(self, method: str, path: str, ok_statuses=(), **kwargs):
        """Returns the JSON body, or None for an empty body or a status in
        `ok_statuses`. Retries 429 and 5xx, which App Store Connect answers
        intermittently."""
        url = path if path.startswith("http") else f"{BASE_URL}{path}"
        for attempt in range(1, RETRIES + 1):
            headers = {
                "Authorization": f"Bearer {self._token()}",
                "Content-Type": "application/json",
            }
            try:
                resp = self._session.request(
                    method, url, headers=headers, timeout=60, **kwargs
                )
            except requests.RequestException as exc:
                if attempt == RETRIES:
                    raise AscError(f"ASC {method} {path} failed: {exc!r}")
                print(f"ASC {method} {path} raised {exc!r} (attempt {attempt})")
                time.sleep(5 * attempt)
                continue
            if resp.status_code in (429,) or resp.status_code >= 500:
                if attempt == RETRIES:
                    raise AscError(
                        f"ASC {method} {path} failed ({resp.status_code}): {resp.text}"
                    )
                print(f"ASC {method} {path} -> {resp.status_code} (attempt {attempt})")
                time.sleep(5 * attempt)
                continue
            if resp.status_code in ok_statuses:
                return None
            if resp.status_code >= 400:
                raise AscError(
                    f"ASC {method} {path} failed ({resp.status_code}): {resp.text}"
                )
            if resp.status_code == 204 or not resp.content:
                return None
            return resp.json()
        return None


def marketing_version(pubspec: Path = Path("pubspec.yaml")) -> str:
    match = re.search(
        r"^version:\s*([0-9]+\.[0-9]+\.[0-9]+)",
        pubspec.read_text(encoding="utf-8"),
        re.M,
    )
    if not match:
        raise AscError("Could not parse marketing version from pubspec.yaml")
    return match.group(1)


def find_app_id(client: AscClient, bundle_id: str) -> str:
    body = client.request("GET", "/apps", params={"filter[bundleId]": bundle_id})
    data = body["data"]
    if not data:
        raise AscError(f"No App Store Connect app for bundle ID {bundle_id}")
    return data[0]["id"]


def wait_for_valid_build(
    client: AscClient,
    app_id: str,
    version: str,
    build_number: str,
    platform: str,
    timeout: int = PROCESSING_TIMEOUT_SECONDS,
    poll: int = POLL_SECONDS,
) -> dict:
    # Build numbers restart for every marketing version, so the version and the
    # platform are part of the lookup.
    deadline = time.time() + timeout
    while time.time() < deadline:
        body = client.request(
            "GET",
            "/builds",
            params={
                "filter[app]": app_id,
                "filter[version]": build_number,
                "filter[preReleaseVersion.version]": version,
                "filter[preReleaseVersion.platform]": platform,
                "sort": "-uploadedDate",
                "limit": "10",
            },
        )
        candidates = body.get("data") or []
        if candidates:
            build = candidates[0]
            state = build["attributes"].get("processingState")
            print(f"Build {version} ({build_number}) processingState={state}")
            if state == "VALID":
                return build
            if state in {"FAILED", "INVALID"}:
                raise AscError(f"Build {build_number} ended in {state}.")
        else:
            print(f"Build {version} ({build_number}) not visible yet; waiting…")
        time.sleep(poll)
    raise AscError(f"Timed out waiting for build {build_number} to become VALID.")


def ensure_export_compliance(client: AscClient, build: dict) -> None:
    if build["attributes"].get("usesNonExemptEncryption") is not None:
        return
    print("Setting usesNonExemptEncryption=false on the build…")
    client.request(
        "PATCH",
        f"/builds/{build['id']}",
        json={
            "data": {
                "type": "builds",
                "id": build["id"],
                "attributes": {"usesNonExemptEncryption": False},
            }
        },
    )


def ensure_external_group(client: AscClient, app_id: str, name: str) -> str:
    body = client.request(
        "GET",
        "/betaGroups",
        params={
            "filter[app]": app_id,
            "filter[name]": name,
            "filter[isInternalGroup]": "false",
            "limit": "50",
        },
    )
    # filter[name] also matches by prefix on some responses; require equality.
    for group in body.get("data") or []:
        if group["attributes"].get("name") == name:
            print(f"External group '{name}': {group['id']}")
            return group["id"]
    print(f"External group '{name}' does not exist; creating it…")
    created = client.request(
        "POST",
        "/betaGroups",
        json={
            "data": {
                "type": "betaGroups",
                "attributes": {
                    "name": name,
                    "isInternalGroup": False,
                    "feedbackEnabled": True,
                },
                "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
            }
        },
    )
    return created["data"]["id"]


def add_build_to_group(client: AscClient, group_id: str, build_id: str) -> None:
    # 409: the build is already in the group.
    client.request(
        "POST",
        f"/betaGroups/{group_id}/relationships/builds",
        ok_statuses=(409,),
        json={"data": [{"type": "builds", "id": build_id}]},
    )


def get_build_beta_detail(client: AscClient, build_id: str) -> dict:
    # The detail can appear a moment after the build turns VALID.
    for _ in range(10):
        body = client.request("GET", f"/builds/{build_id}/buildBetaDetail")
        detail = (body or {}).get("data")
        if detail:
            return detail
        time.sleep(6)
    raise AscError(f"Build {build_id} has no beta detail after waiting.")


def enable_auto_notify(client: AscClient, detail: dict) -> None:
    if detail["attributes"].get("autoNotifyEnabled"):
        return
    client.request(
        "PATCH",
        f"/buildBetaDetails/{detail['id']}",
        json={
            "data": {
                "type": "buildBetaDetails",
                "id": detail["id"],
                "attributes": {"autoNotifyEnabled": True},
            }
        },
    )


def submit_for_beta_review(client: AscClient, build_id: str, detail: dict) -> None:
    state = detail["attributes"].get("externalBuildState")
    print(f"External build state: {state}")
    if state == "READY_FOR_BETA_SUBMISSION":
        print("Submitting the build for Beta App Review…")
        client.request(
            "POST",
            "/betaAppReviewSubmissions",
            json={
                "data": {
                    "type": "betaAppReviewSubmissions",
                    "relationships": {
                        "build": {"data": {"type": "builds", "id": build_id}}
                    },
                }
            },
        )
    elif state == "BETA_REJECTED":
        raise AscError(
            "Beta App Review rejected this build. Open TestFlight in App Store "
            "Connect for the reason, then upload a new build."
        )
    elif state == "MISSING_EXPORT_COMPLIANCE":
        raise AscError(
            "The build is missing export compliance; answer it in App Store Connect."
        )
    else:
        print("No submission needed (already reviewed, in review, or testing).")


def main() -> None:
    required = [
        "APP_STORE_CONNECT_API_KEY_ID",
        "APP_STORE_CONNECT_ISSUER_ID",
        "APP_STORE_CONNECT_API_PRIVATE_KEY",
        "BUNDLE_ID",
        "PLATFORM",
        "BUILD_NUMBER",
        "EXTERNAL_GROUPS",
    ]
    missing = [name for name in required if not os.environ.get(name, "").strip()]
    if missing:
        raise AscError(f"Missing environment: {', '.join(missing)}. See docs/deploy.md")

    platform = os.environ["PLATFORM"].strip()
    if platform not in {"IOS", "MAC_OS"}:
        raise AscError(f"PLATFORM must be IOS or MAC_OS, got {platform!r}")
    groups = [g.strip() for g in os.environ["EXTERNAL_GROUPS"].split(",") if g.strip()]
    if not groups:
        raise AscError("EXTERNAL_GROUPS has no group name.")

    client = AscClient(
        os.environ["APP_STORE_CONNECT_API_KEY_ID"],
        os.environ["APP_STORE_CONNECT_ISSUER_ID"],
        os.environ["APP_STORE_CONNECT_API_PRIVATE_KEY"],
    )
    version = marketing_version()
    build_number = os.environ["BUILD_NUMBER"].strip()
    print(f"{platform} {version} (CFBundleVersion={build_number}) -> {groups}")

    app_id = find_app_id(client, os.environ["BUNDLE_ID"].strip())
    build = wait_for_valid_build(client, app_id, version, build_number, platform)
    ensure_export_compliance(client, build)

    for name in groups:
        group_id = ensure_external_group(client, app_id, name)
        add_build_to_group(client, group_id, build["id"])
        print(f"Added the build to '{name}'.")

    detail = get_build_beta_detail(client, build["id"])
    enable_auto_notify(client, detail)
    submit_for_beta_review(client, build["id"], detail)
    print(f"https://appstoreconnect.apple.com/apps/{app_id}/testflight/groups")


if __name__ == "__main__":
    try:
        main()
    except AscError as error:
        print(f"::error::{error}", file=sys.stderr)
        raise SystemExit(1)
