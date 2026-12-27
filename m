From: Jesse Guo <jesseguocn@qq.com>
Subject: [PATCH 0/3] Input: xpad - add support for the Beitong BTP-KP20
 gamepad
Date: Sun, 27 Dec 2026 23:57:41 +0800
Message-Id: <20261227-xpad-kp20-v1-0-25261902da5a@outlook.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqAIBAF0KsMf52gsxDxKtHCcqwhKFGIILp70
 DvAe9ClqXREetDk0q7ngUhuICxbOlYxmhEJbNk7Zm/umrLZK1tj5+JDCSEtljEQapOi93+N0/t
 +y5s3IFsAAAA=
X-Change-ID: 20261226-xpad-kp20-0bf68f88ac02
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Jesse Guo <JesseGuoTech@outlook.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2328; i=jesseguocn@qq.com;
 h=from:subject:message-id; bh=7uCs67XKvKemqiqgsdzV+LqbCWsByg8zkFgJrAhG7Vs=;
 b=owEBbQKS/ZANAwAKAdI5FmzbxivyAcsmYgBrMTV4BHiFr5x2xrQYinQM7G4+iuH8hBBY+gMKe
 D9ovYj3gZ+JAjMEAAEKAB0WIQQC4Tk8UXS6Y0KWYg3SORZs28Yr8gUCazE1eAAKCRDSORZs28Yr
 8uKmD/9w1op2zhjwkCN/Nu5XoOoon/BYlHeLZmg25fqV4bcYXNai+CsfMy2quZummzG7cx7+v/J
 2qsw7rbpqCkpH3Z5c/vs2SCp4OloQjLEonA+e4rBV0eL42EulgWcPU5/jTEsVISqqkbf4VCwWMD
 OFdU1yHGvL12mq6y0JGnt4X0yc/BYawThzHvLT1AiZ9wrFnu4TvkAOFTF0f4vHpyaeOYnIVE3vb
 a0r29GqcZAKRlL+zd/zkrjZlnDOhKRD94K6uQa62nc8V88tiQpIAeQBnIaIbNef8W6pbXKeBswN
 PLb7VnN+1P4Q0q4fwIBytnoTTvHzq3l3aZnNqbj2pbzNpzR6Ilq77b9meBlOyr9KkKaQOdAn0tN
 6yGd6+EDmKSXBzw/rkS6t/pia/YxyR7J1/NvxgIY3k95NBGDebtKMNAa2dk3RzpNsOQRrIgqH/N
 w27Pivh75rhHmv6QgCFVa2y6fkpB2lHOq8d9XJlEIR1Kf1NnQTsVPmrBEcnAkywHf6s+fVDXs7A
 qLR4Ri7dfmR4nnHaTwTqhNwxmLE9JE4t2uTCx9a2SwKPNXfYim/iOzIVVAb9itog2V9HAtB22rQ
 DxtMGkE09L5LTMUJDpYqRVRX86metqCKemVryEtDgcBobNvDXL+m0AnmK9TTyEJVcMkWX9+ahjz
 ABhPk/rIm/HwqvQ==
X-Developer-Key: i=jesseguocn@qq.com; a=openpgp;
 fpr=99FD0EC891CAE80A011478EB24068CA03442C4B1
X-Endpoint-Received: by B4 Relay for jesseguocn@qq.com/default with auth_id=2015
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes an issue where the Beitong BTP-KP20 falls back
to Nintendo Switch mode shortly after connecting, both over USB
(20bc:5126) and via its 2.4 GHz wireless receiver (20bc:5128).

While investigating, I found two previous proposals: querying the
Microsoft OS 1.0 Extended Compatible ID descriptors by VegetablCat
[1], and sending a 7-packet interrupt OUT sequence by Zixing Liu [2].
Only [2] worked on my hardware. Further testing showed that sending
just the Xbox 360 steady player one LED command (01 03 06) during
initialization is enough to keep the controller in XInput mode.

The first two patches prepare the driver for this quirk by storing
device-specific flags as a bitmask and factoring out the existing
command submission logic. Neither is intended to change existing
behavior.

The third patch introduces the KP20-specific initialization quirk,
using the existing command slot (XPAD_OUT_CMD_IDX) independently
of LED support.

I've tested each of my patches incrementally on my hardware with both
connection methods. The original fallback behavior was reproducible
after each of the first two patches. With the full series applied,
both devices remained in XInput mode throughout the 30-second
observation period without re-enumerating.

I also build-tested each patch with all four combinations of
CONFIG_JOYSTICK_XPAD_LEDS and CONFIG_JOYSTICK_XPAD_FF Kconfig
options.

AI coding Agents including Codex and Antigravity assisted me with
test automation, log analysis, code refactoring, and submission
text.

[1] https://lore.kernel.org/linux-input/tencent_72D4D10513DFB685733F4F75EDA62F6EE107@qq.com/
[2] https://lore.kernel.org/linux-input/20260102030154.197749-3-liushuyu@aosc.io/

Signed-off-by: Jesse Guo <JesseGuoTech@outlook.com>
---
Jesse Guo (3):
      Input: xpad - replace the bool quirk flag with a bitmask in struct usb_xpad
      Input: xpad - factor out the xpad_send_command() helper
      Input: xpad - keep the Beitong BTP-KP20 in XInput mode

 drivers/input/joystick/xpad.c | 87 +++++++++++++++++++++----------------------
 1 file changed, 43 insertions(+), 44 deletions(-)
---
base-commit: 3bfda387372dbf0fb6aca8d59d1dc16eab36c874
change-id: 20261226-xpad-kp20-0bf68f88ac02

Best regards,
-- 
Jesse Guo <JesseGuoTech@outlook.com>

