From: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
Date: Mon, 28 Dec 2026 19:21:58 -0500
Subject: [PATCH] HID: bpf: Add fixup for stuck KEY_PLAY on Bose QC 2 HP
 (USB)
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-bose-qc2-play-fixup-v1-1-3f858746f509@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2M0QpAQBAAf0X7bItNzvkVeThnsSXOXUSXf3d5n
 KaZCIG9cIA2i+D5kiD7lqDMM7CL2WZGGRMDFVSXRA0Oe2A8LKFbzYOT3KdDXVeqssqoUROk0nl
 O4r92/ft+dhdST2UAAAA=
X-Change-ID: 20261228-bose-qc2-play-fixup-96474c7a7d92
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-kernel@vger.kernel.org, linux-input@vger.kernel.org, 
 bpf@vger.kernel.org, Yongzhen Ren <yongzhen.ren.0423@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798503722; l=9085;
 i=yongzhen.ren.0423@gmail.com; s=20261228; h=from:subject:message-id;
 bh=lCZwKa7Lxv6rOqwkDAmnA6/48GwhD3yKZKh47oj4tDA=;
 b=xYLkAbGk6JpDE5YEo3cIT7XGst5uoYfhn6D1Jc15Frtcbs7RjYOqrGEbwdXOPmjC3ZeYQphM3
 RGZVkdPSkIeA5zCz6wuVxW8vjd/3LHjt3pjs4VskTFvZpUAQRK/g05S
X-Developer-Key: i=yongzhen.ren.0423@gmail.com; a=ed25519;
 pk=CRKAQZmSd7CkvlmfBRdisfFN44IjL3u1USea610e/V8=
X-Endpoint-Received: by B4 Relay for yongzhen.ren.0423@gmail.com/20261228 with auth_id=2031
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Bose QuietComfort Headphones (2nd Gen) in USB mode (05a7:4083,
"Bose QC 2 HP (USB)") expose a 176-byte Consumer Control + Telephony
HID report descriptor on interface 1 (verified on bcdDevice 31.45 and
31.57).

When pressing the headset's Play/Pause button, evtest and hid-recorder
show that pausing sends Play/Pause (0x0c00cd) = 1 followed ~1-8 ms
later by 0, whereas resuming sends Play (0x0c00b0) = 1 without a
matching release report (0). Because the input item at offset 42 (data
byte 43) declares Play/Pause/Fast Forward/Rewind (0xB0/0xB1/0xB3/0xB4)
as Input (Data,Var,Abs,NoPreferred) (0x81 0x22) rather than Relative,
hid-input leaves KEY_PLAY stuck pressed until another button sends a
subsequent report. Under compositors that auto-repeat XF86AudioPlay
(such as KDE Plasma Wayland), this triggers continuous play/pause
toggling.

Add a HID-BPF report descriptor fixup changing data byte 43 from 0x22
to 0x06 (Data,Var,Rel, also clearing NoPreferred to match Mute at
offsets 64..65), so hid-input synthesizes a key-release event
immediately after each press.

Verified via evtest and hid-recorder on Linux 7.0.0 with udev-hid-bpf
2.1.0:
- With the fixup loaded, evtest shows KEY_PLAY 1 immediately followed
  by KEY_PLAY 0, and the auto-repeat toggling under KDE Plasma Wayland
  no longer occurs.
- Subsequent reports for Volume Up, Volume Down, Play/Pause, Next, and
  Previous all have bit 4 (Play) cleared to 0, so switching this field
  to Relative causes no spurious KEY_PLAY triggers.
- The headset has no physical Fast Forward or Rewind buttons (double-
  and triple-tap emit Scan Next/Previous Track in the separate 0x81
  0x02 field at offsets 24..25), so converting the shared 4-bit field
  has no functional downside.

Signed-off-by: Yongzhen Ren <yongzhen.ren.0423@gmail.com>
---
Captured hid-recorder trace on bcdDevice 31.57 (Report ID 0x11)
showing Play = 1 omitting its release report and subsequent Volume Up,
Volume Down, Play/Pause, Next, and Previous reports all having bit 4
(Play) cleared to 0:

Play/Pause (pause -> press + release):
  E: 000000.000000 3 11 01 00
  E: 000000.007885 3 11 00 00
Play (resume -> press only, no release report):
  E: 000002.456105 3 11 10 00
Volume Up (bit 4 is 0, not 1 -> press + release):
  E: 000006.296125 3 11 00 01
  E: 000006.303983 3 11 00 00
Volume Down (bit 4 is 0 -> press + release):
  E: 000008.736044 3 11 00 02
  E: 000008.744075 3 11 00 00
Play/Pause (pause -> press + release):
  E: 000011.528098 3 11 01 00
  E: 000011.536046 3 11 00 00
Play (resume -> press only, no release report):
  E: 000015.368190 3 11 10 00
Play/Pause (pause, bit 4 is 0 -> press + release):
  E: 000019.024211 3 11 01 00
  E: 000019.032185 3 11 00 00
Double-tap / Scan Next Track (press + release):
  E: 000020.728235 3 11 02 00
  E: 000020.736185 3 11 00 00
Triple-tap / Scan Previous Track (press + release):
  E: 000023.992325 3 11 04 00
  E: 000024.000239 3 11 00 00
---
 drivers/hid/bpf/progs/Bose__QC-2-HP.bpf.c | 123 ++++++++++++++++++++++++++++++
 1 file changed, 123 insertions(+)

diff --git a/drivers/hid/bpf/progs/Bose__QC-2-HP.bpf.c b/drivers/hid/bpf/progs/Bose__QC-2-HP.bpf.c
new file mode 100644
index 000000000..c1bf6f43d
--- /dev/null
+++ b/drivers/hid/bpf/progs/Bose__QC-2-HP.bpf.c
@@ -0,0 +1,123 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/* Copyright (c) 2026 Yongzhen Ren
+ */
+
+#include "vmlinux.h"
+#include "hid_bpf.h"
+#include "hid_bpf_helpers.h"
+#include <bpf/bpf_tracing.h>
+
+#define VID_BOSE		0x05A7
+#define PID_BOSE_QC_2_HP	0x4083
+#define BOSE_RDESC_SIZE		176
+#define PLAY_INPUT_ITEM_OFFSET	42
+
+HID_BPF_CONFIG(
+	HID_DEVICE(BUS_USB, HID_GROUP_GENERIC, VID_BOSE, PID_BOSE_QC_2_HP)
+);
+
+/*
+ * Bose QuietComfort Headphones (2nd Gen) in USB mode (05a7:4083) expose a
+ * 176-byte Consumer Control + Telephony HID report descriptor on interface 1
+ * (verified on bcdDevice 31.45 with Report ID 0x01 and 31.57 with 0x11).
+ *
+ * When pressing the headset's Play/Pause button:
+ * - Pausing emits Play/Pause (0x0c00cd) = 1 followed ~1-8 ms later by 0.
+ * - Resuming emits Play (0x0c00b0) = 1 without a matching release report,
+ *   leaving KEY_PLAY stuck pressed until another button sends a new report.
+ *   Under compositors that auto-repeat XF86AudioPlay (e.g. KDE Plasma
+ *   Wayland), this causes rapid play/pause toggling.
+ *
+ * hid-recorder confirms that subsequent reports for other buttons (Volume Up,
+ * Volume Down, Play/Pause, Next, Previous) all have bit 4 (Play) cleared to 0,
+ * so marking this field Relative does not cause spurious KEY_PLAY events.
+ * The headset has no physical Fast Forward/Rewind buttons (double-/triple-tap
+ * emit Scan Next/Previous Track in the separate 0x81 0x02 field at 24..25),
+ * so converting the shared 4-bit field (Play, Pause, Fast Forward, Rewind)
+ * has no functional downside.
+ *
+ * Relevant Consumer Control portion of the original 176-byte descriptor
+ * (bcdDevice 31.57; offset 7 is 0x01 on bcdDevice 31.45):
+ *
+ * 0x05, 0x0c,        // Usage Page (Consumer Devices)          0
+ * 0x09, 0x01,        // Usage (Consumer Control)               2
+ * 0xa1, 0x01,        // Collection (Application)               4
+ * 0x85, 0x11,        //  Report ID (17)                        6
+ * 0x15, 0x00,        //  Logical Minimum (0)                   8
+ * 0x25, 0x01,        //  Logical Maximum (1)                  10
+ * 0x09, 0xcd,        //  Usage (Play/Pause)                   12
+ * 0x09, 0xb5,        //  Usage (Scan Next Track)              14
+ * 0x09, 0xb6,        //  Usage (Scan Previous Track)          16
+ * 0x09, 0xb7,        //  Usage (Stop)                         18
+ * 0x75, 0x01,        //  Report Size (1)                      20
+ * 0x95, 0x04,        //  Report Count (4)                     22
+ * 0x81, 0x02,        //  Input (Data,Var,Abs)                 24
+ * 0x15, 0x00,        //  Logical Minimum (0)                  26
+ * 0x25, 0x01,        //  Logical Maximum (1)                  28
+ * 0x09, 0xb0,        //  Usage (Play)                         30
+ * 0x09, 0xb1,        //  Usage (Pause)                        32
+ * 0x09, 0xb3,        //  Usage (Fast Forward)                 34
+ * 0x09, 0xb4,        //  Usage (Rewind)                       36
+ * 0x75, 0x01,        //  Report Size (1)                      38
+ * 0x95, 0x04,        //  Report Count (4)                     40
+ * 0x81, 0x22,        //  Input (Data,Var,Abs,NoPref)          42 (data byte 43 -> 0x06)
+ * 0x15, 0x00,        //  Logical Minimum (0)                  44
+ * 0x25, 0x01,        //  Logical Maximum (1)                  46
+ * 0x09, 0xe9,        //  Usage (Volume Up)                    48
+ * 0x09, 0xea,        //  Usage (Volume Down)                  50
+ * 0x75, 0x01,        //  Report Size (1)                      52
+ * 0x95, 0x02,        //  Report Count (2)                     54
+ * 0x81, 0x02,        //  Input (Data,Var,Abs)                 56
+ * 0x09, 0xe2,        //  Usage (Mute)                         58
+ * 0x75, 0x01,        //  Report Size (1)                      60
+ * 0x95, 0x01,        //  Report Count (1)                     62
+ * 0x81, 0x06,        //  Input (Data,Var,Rel)                 64
+ * 0x75, 0x01,        //  Report Size (1)                      66
+ * 0x95, 0x05,        //  Report Count (5)                     68
+ * 0x81, 0x01,        //  Input (Cnst,Arr,Abs)                 70
+ * 0xc0,              // End Collection                        72
+ *
+ * Changing item at offset 42, data byte 43 from 0x22 to 0x06 (Data,Var,Rel,
+ * also clearing NoPreferred to match Mute at offsets 64..65) instructs
+ * hid-input to synthesize a key-release event immediately after each press.
+ */
+
+SEC(HID_BPF_RDESC_FIXUP)
+int BPF_PROG(hid_rdesc_fixup_bose_qc2, struct hid_bpf_ctx *hctx)
+{
+	__u8 *data = hid_bpf_get_data(hctx, 0 /* offset */,
+				      HID_MAX_DESCRIPTOR_SIZE);
+
+	if (!data)
+		return 0; /* EPERM check */
+
+	if (hctx->size == BOSE_RDESC_SIZE &&
+	    data[PLAY_INPUT_ITEM_OFFSET] == 0x81 &&
+	    data[PLAY_INPUT_ITEM_OFFSET + 1] == 0x22)
+		data[PLAY_INPUT_ITEM_OFFSET + 1] = 0x06;
+
+	return 0;
+}
+
+HID_BPF_OPS(bose_qc2_hp) = {
+	.hid_rdesc_fixup = (void *)hid_rdesc_fixup_bose_qc2,
+};
+
+SEC("syscall")
+int probe(struct hid_bpf_probe_args *ctx)
+{
+	/*
+	 * Only apply to interface 1 (176-byte Consumer Control descriptor),
+	 * not interface 0 (126-byte vendor HID descriptor).
+	 */
+	if (ctx->rdesc_size == BOSE_RDESC_SIZE &&
+	    ctx->rdesc[PLAY_INPUT_ITEM_OFFSET] == 0x81 &&
+	    ctx->rdesc[PLAY_INPUT_ITEM_OFFSET + 1] == 0x22)
+		ctx->retval = 0;
+	else
+		ctx->retval = -EINVAL;
+
+	return 0;
+}
+
+char _license[] SEC("license") = "GPL";

---
base-commit: 2bab49aaaa1c97aa7bb5a8ba8cbf80d2019981f1
change-id: 20261228-bose-qc2-play-fixup-96474c7a7d92

Best regards,
-- 
Yongzhen Ren <yongzhen.ren.0423@gmail.com>

