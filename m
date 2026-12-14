From: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
Subject: [PATCH v2 0/2] HID: asus: Support the Zenbook A14 keyboard
Date: Mon, 14 Dec 2026 22:55:03 +0100
Message-Id: <20261214-b4-hid-asus-a14-v2-0-515a167c5295@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALdlIGsC/x3MPQqAMAxA4atIZgNN/UG9ijhUG20WlQZFkN7d4
 vgN772gHIUVhuKFyLeoHHuGLQtYgts3RvHZYI1tyVKNc41BPDq9FF12VxnqO994IoJcnZFXef7
 jOKX0ARJwjAhhAAAA
X-Change-ID: 20261214-b4-hid-asus-a14-830198d5d111
To: Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-input@vger.kernel.org, Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797285303; l=1689;
 i=serdeliuk@yahoo.com; s=20240326; h=from:subject:message-id;
 bh=IqY5AUqrBwlRt4rYaEfoNjlIs8SEd5uiAv3RgPlcJl8=;
 b=1YFDkSXxB9I4zzWP98oSw8RykdKdLvk1nWVZidOYX36o1aCgmakNuJCmcru0XU8RdO23Zd0VY
 bv/j6v8xV92DZvlrVKDgNZwghsTgOvagKH+SBfCDSPwYSxrS5m0VsC5
X-Developer-Key: i=serdeliuk@yahoo.com; a=ed25519;
 pk=aWyveUE11qfDOOlRIFayXukrNn39BvZ9k9uq94dAsgY=
X-Endpoint-Received: by B4 Relay for serdeliuk@yahoo.com/20240326 with auth_id=147
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This adds the keyboard of the Asus Zenbook A14 (UX3407QA) to hid-asus,
with the Fn keys and the keyboard backlight.

In v1 this was a separate driver, hid-asus-ec. Jiri asked to have it as
part of hid-asus, so this series does that. Sorry that it took so long.

The keyboard part follows the Zenbook A16 support from Konrad Dybcio.

Tested on my UX3407QA with GNOME.

Fn lock does not work yet, the EC does not switch the F keys on this
laptop. Fn+Esc is only reported as a key.

Note that the airplane mode LED patch for the ExpertBook P5440FA uses
the same ID 0B05:0220 for a different device:
https://lore.kernel.org/r/20261212051522.83096-1-abu378072@gmail.com
Both can share one entry, the backlight is only set up if the device has
the report 0x5a.

Changes in v2:
- Move the support into hid-asus, no new driver and no new Kconfig
  option
- Report the new backlight level to userspace, v1 was sending fake key
  presses for this
- Enable the backlight again after a suspend
- Link to v1: https://lore.kernel.org/r/20251221-add-support-for-the-asus-hid-ec-v1-1-35d7d70fbbfc@yahoo.com

Signed-off-by: Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>
---
Alexandru Marc Serdeliuc (2):
      HID: asus: Add support for the Zenbook A14 keyboard
      HID: asus: Add the keyboard backlight of the Zenbook A14

 drivers/hid/hid-asus.c | 135 ++++++++++++++++++++++++++++++++++++++++++++++++-
 drivers/hid/hid-ids.h  |   1 +
 2 files changed, 135 insertions(+), 1 deletion(-)
---
base-commit: 8904c4efc91bbc1d80f86a095b3daa17079440d9
change-id: 20261214-b4-hid-asus-a14-830198d5d111

Best regards,
-- 
Alexandru Marc Serdeliuc <serdeliuk@yahoo.com>

