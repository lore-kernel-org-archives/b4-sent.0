From: Vasiliy Doylov <neko@altlinux.org>
Subject: [PATCH 0/2] media: i2c: Add ON Semiconductor LC89821x VCM driver
Date: Sat, 12 Dec 2026 23:04:05 +0300
Message-Id: <20261212-lc89821x-v1-0-6cf5f1e1f5e0@altlinux.org>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQ5AMBAE0KvIfmuybUTKVcQHa7EiSItIGndXf
 L7JzATw7IQ9lEkAx6d4WZcInSZAY7MMrKSLBoMm19rkaiZbWKMvRYhFTDKyiBDrm+Neru+qqn/
 7o52Y9ncP9/0AY4SeJmwAAAA=
X-Change-ID: 20261126-lc89821x-c0091124c800
To: Frieder Hannenheim <git@fhannenheim.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>
Cc: Dave Stevenson <dave.stevenson@raspberrypi.com>, 
 David Heidelberg <david@ixit.cz>, David Sultaniiazov <x1z53@altlinux.org>, 
 linux-media@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 ~postmarketos/upstreaming@lists.sr.ht, Vasiliy Doylov <neko@altlinux.org>, 
 Vasiliy Doylov <nekocwd@mainlining.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1928; i=neko@altlinux.org;
 h=from:subject:message-id; bh=JVQpdth3jonoXzdnZBfkR+huft3542dxkOrZSLeZvQY=;
 b=owEBiQJ2/ZANAwAIARqnoh2z/c/oAcsmYgBrHajCdTgLjIClA0wF8+h/8JqafRCISZovX1m0x
 8EKIxCXATyJAk8EAAEIADkWIQSoUhUyqEiYsiHywZ4ap6Ids/3P6AUCax2owhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwyLDIACgkQGqeiHbP9z+hpnxAAmkM2MGQWwHFKc12KaE2H/DA60OhsSME
 NOFStRxhoVL/GmBLFsZ6aRfOIHlhUkwqX093zQ42caBUyBd2WiUMaVQs6Mc4i/lOZN/YMohgTi2
 zPnenUkDUYV4GRfOswZHl8KxK9NYNwMJ6ul8fuQcUS2OhUqBc5ImzJoWbZMmTBEgC0najgzzw9z
 OgvQQB/TGXGHg+Gbmp9kyUI3d0p5W/HPwdJPngAoeq89NlbwJkyyGIw9rOQwYXSZyKkFRHeB9th
 9kKtRi58G9XEo6Olh+FpDXJlreBGe3ChPwv6TeVKrB9NBN+fV+oLwjsTr3Nn9K2HmUrFDF1Ue3V
 60SEOelwKYCDSlIokQLhxZgL0TUAcjkH5/EBaRQQ2BbldUYUL2tR9DmV7JcpVWqi/Nbz3DCWN4i
 3kfw1C0yif1rGuNu6iE8jyH5m2+y0txE0tlVYjcxmCD4sLTjRGm2u7ThqWvTWXHFI1hIG5QKQgJ
 pwBvlXaxNpm1NNy8x1vnSZKkRc4n0gHtOONUW+0UBcoo4fOgzaJQ3xbbUz5ht2NvHZUZHDCnVeg
 193sXG935nnboldRplIzA2tjhPydeLdiQ3CPmUwgHK/XgiQXTmHIiLQkJgsF3kluBsG7tADNMFi
 pCN0/FMcFzkfhITYb4U38ft9d1r3BwuIlz37q2EYXXhpuRXIPi5o=
X-Developer-Key: i=neko@altlinux.org; a=openpgp;
 fpr=A8521532A84898B221F2C19E1AA7A21DB3FDCFE8
X-Endpoint-Received: by B4 Relay for neko@altlinux.org/default with auth_id=966
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add devicetree bindings and a V4L2 subdevice driver for the ON
Semiconductor LC89821x family of closed-loop autofocus voice coil motor
controllers, supporting the LC898217XC (OnePlus 6 / 6T) and LC898219XI
(Google Pixel 3 / 3 XL / 3a / 3a XL).

Both chips use Hall-effect feedback with factory calibration stored in
on-chip EEPROM and share the same core register interface, with the
LC898219XI differing in chip ID, standby release sequence, and 12-bit
signed target position range.

This series combines and builds on:
 - LC898217XC v5 submission by Vasiliy Doylov:
   https://lore.kernel.org/all/20260411-media-i2c-lc898217xc-initial-driver-v5-0-c71ddcf40bad@mainlining.org/
 - LC898219XI driver work by Frieder Hannenheim:
   https://gitlab.com/sdm670-mainline/linux/-/merge_requests/13

All review comments from the LC898217XC v5 thread (including squashing
the MAINTAINERS additions into their respective patches) have been
addressed. Krzysztof Kozlowski's earlier Reviewed-by tag on the
LC898217XC-only binding was intentionally dropped because the binding
now adds onnn,lc898219xi and updates the supply and hardware description.

Signed-off-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Vasiliy Doylov <neko@altlinux.org>
---
Vasiliy Doylov (2):
      dt-bindings: media: i2c: Add ON Semiconductor LC89821x VCM
      media: i2c: Add driver for LC89821x VCM

 .../bindings/media/i2c/onnn,lc898217xc.yaml        |  59 +++
 MAINTAINERS                                        |   8 +
 drivers/media/i2c/Kconfig                          |  10 +
 drivers/media/i2c/Makefile                         |   1 +
 drivers/media/i2c/lc89821x.c                       | 411 +++++++++++++++++++++
 5 files changed, 489 insertions(+)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261126-lc89821x-c0091124c800

Best regards,
--  
Vasiliy Doylov <neko@altlinux.org>

