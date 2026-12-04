From: Yassine Ouamer <yassine.ouamer@proton.me>
Subject: [PATCH v2 0/4] HID: bpf: two fixes for the device event buffer
Date: Fri, 04 Dec 2026 21:36:54 +0100
Message-Id: <20261204-hid-bpf-event-buffer-v2-0-188e8e960231@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ7CIBREr9L8td/Qgli78h6mC6Efi4nQACWap
 neX1gO4meQlM/MWiBQsReiqBQJlG613BZpDBXq8uwehHQpDwxpZl8DRDqgmg5TJJVSzMRRQsIt
 oxVmyVmgo0ymQse/99tb/OM7qSTptX1tjtDH58Nm9ud56fxS5RoYnTlxJTS3n8joFn7w7vgj6d
 V2/co54KsoAAAA=
X-Change-ID: 20261202-hid-bpf-event-buffer-40948476084c
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, bpf@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Yassine Ouamer <yassine.ouamer@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796416619; l=2999;
 i=yassine.ouamer@proton.me; s=20261202; h=from:subject:message-id;
 bh=FKXHZ7BZNnUCHSlQFbYpZbX4511uI+Cd8Q6EcENdg6M=;
 b=ouRImI7KoZXGbOwvyfXuc77zkvPw4oOLoi+Pu1HMXRjc3yMqqvj9akvVKOokrAF5A6vuhdhIE
 z7QxsmQESWIDRAepBmwqeLOTdOb66tj3Jjpsw2eiIV7nw7DUbJCOGfS
X-Developer-Key: i=yassine.ouamer@proton.me; a=ed25519;
 pk=gkJ91ZESe2vybH06g6rhwkRKLj/Uh2p1mvCXczI4azU=
X-Endpoint-Received: by B4 Relay for yassine.ouamer@proton.me/20261202 with auth_id=1727
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two bugs in how dispatch_hid_bpf_device_event() uses device_data, both
from 658ee5a64fcf ("HID: bpf: allocate data memory for device_event BPF
programs"), each fixed with a selftest that fails without it:

- a device whose own report descriptor is refused gets a 0-byte buffer
  (ZERO_SIZE_PTR) when a struct_ops with both a report descriptor fixup
  and a hid_device_event hook is attached, kept after the fixup's
  reprobe, so its first input report oopses (patches 1-2). Found with
  the Apple Siri Remote (4th generation) over Bluetooth LE.

- a report longer than the device's report descriptor declares is
  copied whole into a buffer sized from the descriptor: a slab
  out-of-bounds write with the device's data (patches 3-4).

Tested in a virtme-ng VM (QEMU, x86_64) on hid/for-next 47d0d5ce3cfc,
with the HID selftests' config and KASAN: tools/testing/selftests/hid/
hid_bpf passes 52/52 (2 skips, as before) with /sys/fs/bpf mounted;
without the fixes, the new tests oops and trigger the KASAN report
quoted in patch 3. Not tested: the hid-tools test suite, and the
patched kernel with the real device (its HID-BPF program avoids the
first bug by attaching the report descriptor fixup before its other
hooks).

The analysis, the patches and their commit messages were written with
an AI coding assistant (Claude, by Anthropic).

Signed-off-by: Yassine Ouamer <yassine.ouamer@proton.me>
---
Changes in v2:
- Patch 3: also cut the size given back to the HID core, not only the
  one given to the programs: a program setting ctx->size to 0 kept the
  device's size, and the HID core read past device_data in
  hid_dump_report() and the driver's raw_event(). Reported by Sashiko
  in its review of v1.
- Patch 4: test a program setting ctx->size to 0 too, and fix the
  commit message: without patch 3, hidraw gets nothing, not the whole
  report.
- Link to v1: https://patch.msgid.link/20261202-hid-bpf-event-buffer-v1-0-53e3b6ce8336@proton.me

To: Jiri Kosina <jikos@kernel.org>
To: Benjamin Tissoires <bentiss@kernel.org>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
To: Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org
Cc: bpf@vger.kernel.org
Cc: linux-kselftest@vger.kernel.org

---
Yassine Ouamer (4):
      HID: bpf: don't allocate an empty device event buffer
      selftests/hid: test a device event on a refused report descriptor
      HID: bpf: don't copy a report longer than the device event buffer
      selftests/hid: test a report longer than its descriptor declares

 drivers/hid/bpf/hid_bpf_dispatch.c      |  20 ++++-
 tools/testing/selftests/hid/hid_bpf.c   | 143 ++++++++++++++++++++++++++++++++
 tools/testing/selftests/hid/progs/hid.c |  75 +++++++++++++++++
 3 files changed, 237 insertions(+), 1 deletion(-)
---
base-commit: 47d0d5ce3cfca63a04eabcbeef7086d06240ff97
change-id: 20261202-hid-bpf-event-buffer-40948476084c

Best regards,
--  
Yassine Ouamer <yassine.ouamer@proton.me>

