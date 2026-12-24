From: Peter Favrholdt <linux@how.dk>
Subject: [PATCH 0/2] HID: recognize Win8 PTPHQA certification blob on
 Digitizers page
Date: Thu, 24 Dec 2026 08:55:35 +0100
Message-Id: <20261224-hid-win8-ptphqa-digitizer-page-v1-0-7b188e5f0fb5@how.dk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNwQrCMBCE4Vcpe3YhWbGIryIe0mTbjIcYk1bF0
 nc36vGD4Z+VqhZopVO3UtEHKm6pwe468tGlSRmhmcRIb0X2HBH4iXTkPOd4dxwwYcZbC2fX1mJ
 c8IMcrOlHapFcdMTrd3C+/F2X4ap+/lZp2z5I8q82ggAAAA==
X-Change-ID: 20261223-hid-win8-ptphqa-digitizer-page-20adcb25106f
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Henrik Rydberg <rydberg@bitmath.org>, Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798098936; l=2155;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=ezyQ3qckMj+Pc5CKoYJdBX2SWlC7jIJJsV0M66SbhxM=;
 b=bvPvfoza5jBOnLhODlyexGAgsukzyq6jLDXAjavpUYceuxWXKrBMS8L61oIsdja0jf1eP8sFs
 ZT1ACdlEW5NBL0rTLWBvBvUed2cgndcNxsdX/lY4QFwprbgWf9v6IOV
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some Windows Precision Touchpads, specifically the Elan/Wacom WACF2205
(04F3:3355) ForcePad used in Lenovo Yoga Pro Gen 11 laptops (Yoga Pro 9
15N1X11 and Yoga Pro 7a 15ASH11), declare their 256-byte Win8 PTPHQA
certification blob feature report (Report ID 0x06, usage 0xc5, 8-bit x
256) with Usage Page 0x000d (Digitizers) still active instead of vendor
page 0xff00.

Because hid_scan_feature_usage() only checks 0xff0000c5, these devices
fall back to HID_GROUP_MULTITOUCH / MT_CLS_DEFAULT instead of
HID_GROUP_MULTITOUCH_WIN_8 / MT_CLS_WIN_8, breaking hardware palm
rejection (ABS_MT_TOOL_TYPE), forcing HID_QUIRK_MULTI_INPUT, and
dropping the integrated stylus collection (Yoga Pen Gen 2 on Report ID
0x12).

Patch 1 recognizes 0x000d00c5 alongside 0xff0000c5 in hid-core and
hid-multitouch. Patch 2 adds a corresponding hid selftest covering
group classification, Win8 confidence/palm rejection, and stylus
export.

Tested on Lenovo Yoga Pro 9 15N1X11 (WACF2205:00 04F3:3355):
- Device now classifies as HID_GROUP_MULTITOUCH_WIN_8 (g0004) without
  a spurious duplicate Touchpad input node.
- Finger touch, hardware palm rejection (ABS_MT_TOOL_TYPE), and pen
  input verified on hardware.
- Kernel HID selftests (test_hid_core.py, test_multitouch.py,
  test_tablet.py): 1422 passed, 1281 skipped, 0 failed (including the
  new TestElan_04f3_3355, which failed on g0002 before Patch 1).
- Compile-tested with W=1 against hid/for-next with 0 warnings.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
Peter Favrholdt (2):
      HID: recognize Win8 PTPHQA certification blob on Digitizers usage page
      selftests: hid: add test for Win8 PTP with 0x000d00c5 certification blob

 drivers/hid/hid-core.c                             |  9 +++++-
 drivers/hid/hid-multitouch.c                       |  1 +
 .../testing/selftests/hid/tests/test_multitouch.py | 33 ++++++++++++++++++++++
 3 files changed, 42 insertions(+), 1 deletion(-)
---
base-commit: 2bab49aaaa1c97aa7bb5a8ba8cbf80d2019981f1
change-id: 20261223-hid-win8-ptphqa-digitizer-page-20adcb25106f

Best regards,
--  
Peter Favrholdt <linux@how.dk>

