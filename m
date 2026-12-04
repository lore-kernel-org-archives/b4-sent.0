From: Yassine Ouamer <yassine.ouamer@proton.me>
Date: Fri, 04 Dec 2026 21:36:57 +0100
Subject: [PATCH v2 3/4] HID: bpf: don't copy a report longer than the
 device event buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-hid-bpf-event-buffer-v2-3-188e8e960231@proton.me>
References: <20261204-hid-bpf-event-buffer-v2-0-188e8e960231@proton.me>
In-Reply-To: <20261204-hid-bpf-event-buffer-v2-0-188e8e960231@proton.me>
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-input@vger.kernel.org, bpf@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Yassine Ouamer <yassine.ouamer@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796416619; l=2974;
 i=yassine.ouamer@proton.me; s=20261202; h=from:subject:message-id;
 bh=DN62dmQ3kDEHO7aAqNqslCMCtFs/MmlDZMK9qme5ZVg=;
 b=YnSRDyIcPdDQ+R+VQrtRDTP6L9g+nGkDec1KXKVGlbrESZkMryL4tXqaNXW+KSaZtgUraPBNt
 Xh+AFEQnrHAB/oQiaf3iX0I7ko/eNFshHD4I+7Dy4bc0FngSKLT0amB
X-Developer-Key: i=yassine.ouamer@proton.me; a=ed25519;
 pk=gkJ91ZESe2vybH06g6rhwkRKLj/Uh2p1mvCXczI4azU=
X-Endpoint-Received: by B4 Relay for yassine.ouamer@proton.me/20261202 with auth_id=1727
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dispatch_hid_bpf_device_event() copies each input report whole into
device_data, which is sized from the longest report the device's report
descriptor declares, rounded up to 64 bytes. Nothing makes a device
keep to its descriptor: through uhid (as bluetoothd does for Bluetooth
LE HID) or HIDP, a report is as long as the device sent it, and the HID
core accepts a longer report, ignoring the extra bytes. So once a
HID-BPF program with a hid_device_event hook is attached, a device can
write past device_data, with data of its choosing:

  BUG: KASAN: slab-out-of-bounds in dispatch_hid_bpf_device_event+0x1a9/0x3a0
  Write of size 128 at addr ffff888002baa500 by task hid_bpf/248
  Call Trace:
   __asan_memcpy
   dispatch_hid_bpf_device_event
   __hid_input_report
   hid_safe_input_report
   uhid_char_write

Copy only what fits and give the programs that size; the HID core and
hidraw then get the report cut the same way. Cut the size given back to
the HID core too, not only the programs' one: a program may set
ctx->size to 0, which keeps the size the report came with, and the HID
core would then read device_data up to the device's size, in
hid_dump_report() and the driver's raw_event(). The buffer still holds
the longest report the descriptor declares, so only bytes the descriptor
doesn't define are lost. Dropping such a report instead, as is done
when a program returns a size larger than the buffer, would lose every
report of a device that pads them as soon as a program is attached.

The bug was found while writing a HID-BPF program for that device; the
analysis, this change and its commit message were written with an AI
coding assistant (Claude, by Anthropic).

Fixes: 658ee5a64fcf ("HID: bpf: allocate data memory for device_event BPF programs")
Cc: stable@vger.kernel.org
Signed-off-by: Yassine Ouamer <yassine.ouamer@proton.me>
---
 drivers/hid/bpf/hid_bpf_dispatch.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/hid/bpf/hid_bpf_dispatch.c b/drivers/hid/bpf/hid_bpf_dispatch.c
index 714014560fb8..656fabeff874 100644
--- a/drivers/hid/bpf/hid_bpf_dispatch.c
+++ b/drivers/hid/bpf/hid_bpf_dispatch.c
@@ -50,8 +50,17 @@ dispatch_hid_bpf_device_event(struct hid_device *hdev, enum hid_report_type type
 	if (!hdev->bpf.device_data)
 		return data;
 
+	/*
+	 * A device may send a report longer than its report descriptor
+	 * declares, and so longer than the buffer: the programs get what
+	 * fits, which holds the longest report the descriptor declares.
+	 * Cut *size itself: a program leaving ctx->size at 0 keeps it.
+	 */
+	*size = min(*size, hdev->bpf.allocated_data);
+	ctx_kern.ctx.size = *size;
+
 	memset(ctx_kern.data, 0, hdev->bpf.allocated_data);
-	memcpy(ctx_kern.data, data, *size);
+	memcpy(ctx_kern.data, data, ctx_kern.ctx.size);
 
 	rcu_read_lock();
 	list_for_each_entry_rcu(e, &hdev->bpf.prog_list, list) {

-- 
2.53.0

