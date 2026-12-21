From: Erik Peterson <emcp@enser.io>
Subject: [PATCH 0/2] pinctrl: mediatek: common: fix MT8135 pin
 configuration
Date: Mon, 21 Dec 2026 08:10:25 +0000
Message-Id: <20261221-b4-mt8135-pinctrl-fixes-v1-0-054e384f8299@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOzQ7CIBCEX6Xh7MZCf6R9FeOh4CprlDYsmpqGd
 xc0Hr/ZmdnZBGMgZDFWmwj4IqbZZ5C7Slg3+SsCnTMLVateKqnBtPCIWjYdLORtDHe40IoMh1b
 qbqj1UPeNyOkl4PeQw8fTj/lpbmhjqSsOMzGCCZO3rkgF9x7XCP9fxeSI4xzeZV9K6QOH2nsIr
 wAAAA==
X-Change-ID: 20261218-b4-mt8135-pinctrl-fixes-741859089063
To: Sean Wang <sean.wang@kernel.org>, Linus Walleij <linusw@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Bartosz Golaszewski <brgl@kernel.org>
Cc: Akari Tsuyukusa <akkun11.open@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840636; l=1295;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=QBLJW87qSUoTVZXSEiGjWfYbN/6lBsNsejCxQpmkTco=;
 b=xfPBovFKMVg513E6Q1Zr8LIG0V8ntgumjgDj0yLVsKGOLa6tcQ/x7NIStu0ZoD4wkfkXwtjWY
 /zeGRHVS2xCBYgZvdH/jxPvTdM6Qej/rMYyj3A37dvIyWWRt5+ni8Px
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These two patches fix pin configuration on MT8135. Patch 1 corrects the
input-enable and schmitt writes, which changed the wrong bits. Patch 2
uses the right syscon for the direction, output value and mode of pins 34
to 148. No other SoC changes behaviour.

Tested on an Amazon Fire HD 7 (2014, MT8135) running next-20261218 with
further MT8135 patches that are not posted yet. The kernel was started by
kexec from the vendor 3.10 kernel; a cold boot was not tested. Without
these patches the eMMC and the backlight controller do not work.

Akari Tsuyukusa posted a refactor of the same syscon selection in January
and later withdrew it [1]. These patches do not depend on it and only fix
the existing code.

[1] https://lore.kernel.org/r/20260111092833.466263-1-akkun11.open@gmail.com

---
---
Erik Peterson (2):
      pinctrl: mediatek: common: fix MT8135 input-enable and schmitt bits
      pinctrl: mediatek: common: use the first syscon for MT8135 GPIO and mode

 drivers/pinctrl/mediatek/pinctrl-mtk-common.c | 33 ++++++++++++++-------------
 1 file changed, 17 insertions(+), 16 deletions(-)
---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-mt8135-pinctrl-fixes-741859089063

Best regards,
--  
Erik Peterson <emcp@enser.io>

