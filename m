From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH v2 0/2] i2c: i2c-gpio: Support buses with shared SDA
Date: Wed, 02 Dec 2026 16:15:45 +0300
Message-Id: <20261202-i2c-gpio-shared-sda-v2-0-7b6afaa5ab2a@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/32NzQqDMBCEX0Vy7pZuCFV76nuIh5isZktRyVr7I
 757o733MvDBzHyLEopMoi7ZoiLNLDz0CfQhUy7YviNgn1jpkz5jCmDtoBt5AAk2kgfxFmzbeMy
 1LV1uVFqOkVp+7a9V/WN5NDdy03a1NQLLNMT3rp1x6/03zAgIRWMQvSkLj+b65M+djhO5oOp1X
 b9Q9zNwyQAAAA==
X-Change-ID: 20261202-i2c-gpio-shared-sda-afbd172a9c74
To: Andi Shyti <andi.shyti@kernel.org>, linux-i2c@vger.kernel.org
Cc: Wolfram Sang <wsa+renesas@sang-engineering.com>, 
 Markus Stockhausen <markus.stockhausen@gmx.de>, 
 Linus Walleij <linusw@kernel.org>, Bartosz Golaszewski <brgl@kernel.org>, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796217381; l=1121;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=TDlUN5/UgSvdxeJm7FqkwjIkg2T+50oMPH9vwtOKgLU=;
 b=u18WzRAPCOlFmSH5csI5dFuHqNEnSOpHTF+aLOArpA/RqYQsqGqOYEO/q904zNGZKFTZAsHd5
 64rpQzRFWFVCI/eXk8izkcyqCz70UarLKMsRnjK11Pdsnr51oiXpqVq
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some Realtek based switches share the data line instead of the clock
line among the I2C buses of their SFP cages: the Acorid GLS7700-24F8G-4X
has an SCL per cage and an SDA per four cages. The second patch extends
the shared SCL support of i2c-gpio to SDA. The first one fixes a race in
the release of a shared SCL that the second would make more likely.

---
Changes in v2:
- New patch 1: Release a shared SCL before it can be requested again,
  found by the Sashiko review of v1.
- Patch 2: release a shared line the same way.
- Link to v1: https://patch.msgid.link/20261202-i2c-gpio-shared-sda-v1-1-8b411d498d14@wizle.tech

---
Anatoliy Oleinikov (2):
      i2c: i2c-gpio: Release a shared SCL before it can be requested again
      i2c: i2c-gpio: Enhance driver for buses with shared SDA

 drivers/i2c/busses/i2c-gpio.c | 190 +++++++++++++++++++++++++-----------------
 1 file changed, 113 insertions(+), 77 deletions(-)
---
base-commit: 177501be260dae21d8b095a4ec4c98714a4d9c68
change-id: 20261202-i2c-gpio-shared-sda-afbd172a9c74

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

