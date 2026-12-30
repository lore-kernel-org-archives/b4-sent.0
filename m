From: Anatoliy Oleinikov <admin@wizle.tech>
Subject: [PATCH v3 0/2] i2c: i2c-gpio: Support buses with shared SDA
Date: Wed, 30 Dec 2026 18:43:34 +0000
Message-Id: <20261230-i2c-gpio-shared-sda-v3-0-daf6f996f2c5@wizle.tech>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIANZQNWsC/42Ouw7CMAxFf6XKjIGEQgsT/4EYnMRtjSBFSSmPq
 v9OUiYWxGLp+HF8BxHIMwWxywbhqefArYuwmmXCNOhqAraRhVqqjYwFWBmor9xCaNCThWARsNJ
 WFgq3pshFvLx6qvgxWQ/HD4ebPpHpkiptaAwE2qMzTWq1nmt2iwuyS9OGQ9f65xSql8ny+38vQ
 UKpcyltvi2tzPd3fp1p3lHUpwC9+kOiYAmF3mCFuEat8EsyjuMb1WVeqywBAAA=
X-Change-ID: 20261202-i2c-gpio-shared-sda-afbd172a9c74
To: Wolfram Sang <wsa+renesas@sang-engineering.com>, 
 Andi Shyti <andi.shyti@kernel.org>, 
 Markus Stockhausen <markus.stockhausen@gmx.de>, 
 Bartosz Golaszewski <bartosz.golaszewski@oss.qualcomm.com>, 
 Linus Walleij <linusw@kernel.org>, Bartosz Golaszewski <brgl@kernel.org>
Cc: linux-i2c@vger.kernel.org, linux-gpio@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Anatoliy Oleinikov <admin@wizle.tech>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798658032; l=1395;
 i=admin@wizle.tech; s=20261202; h=from:subject:message-id;
 bh=PGkNfLgApsxEC8eQZ/bMSwSjw5ENfqMrUSyQpqzxuQw=;
 b=PN3U4KZuxbx3TLQ8zwt+5KzYlNnch5oASwOtF4ocjn5xGZSja+IopIYQA1iBm5QOTMY9bGpNQ
 so8JCjh4EGHCSIynA6RQNta6nalVsbBIBLmOTfmJJegXaLnmf3QOthY
X-Developer-Key: i=admin@wizle.tech; a=ed25519;
 pk=hbyYTn3b70/Mc+SQK74Eisxf7NdLpEDQYKQqi8345mA=
X-Endpoint-Received: by B4 Relay for admin@wizle.tech/20261202 with auth_id=1720
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some Realtek based switches share the data line instead of the clock
line among the I2C buses of their SFP cages: the Acorid GLS7700-24F8G-4X
has an SCL per cage and an SDA per four cages. The second patch extends
the shared SCL support of i2c-gpio to SDA. The first one fixes a race in
the release of a shared SCL that the second would make more likely.

Changes in v3:
- Friendly resend with no code changes since v2.
- Collect Bartosz Golaszewski's Reviewed-by on both patches.
- Rebased and re-verified on current kernel tree.
- Link to v2: https://patch.msgid.link/20261202-i2c-gpio-shared-sda-v2-0-7b6afaa5ab2a@wizle.tech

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
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261202-i2c-gpio-shared-sda-afbd172a9c74

Best regards,
--  
Anatoliy Oleinikov <admin@wizle.tech>

