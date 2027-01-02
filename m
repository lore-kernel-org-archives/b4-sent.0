From: Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
Subject: [PATCH v2 0/2] Fix an interpolation overflow and the ncpXXwm474
 table
Date: Sat, 02 Jan 2027 05:34:07 +0100
Message-Id: <20270102-ntc-wm474-v2-0-cafc57b2c2c5@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/02Nyw6CMBAAf4Xs2Zpu5aUn/8NwKHWBNVJMi6gh/
 XdbvHicZDKzgifH5OGUreBoYc+TjaB2GZhB254EXyODkqpEdZDCzka8xrzKxbEs60LVigqNEP2
 Ho47fW+vS/Ng/2xuZOQWSMbCfJ/fZZgsmL3UriRL/ugsKKToilKZuUROe+1HzfW+mEZoQwhcIb
 yuCtAAAAA==
X-Change-ID: 20261230-ntc-wm474-96685282e5a1
To: Guenter Roeck <linux@roeck-us.net>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Sebastian Reichel <sre@kernel.org>
Cc: Linus Walleij <linusw@kernel.org>, 
 Emil Dahl Juhl <juhl.emildahl@gmail.com>, 
 Sascha Hauer <s.hauer@pengutronix.de>, linux-hwmon@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798864448; l=1320;
 i=mikhail.nezhinsky@gmail.com; s=20261230; h=from:subject:message-id;
 bh=/N0z4HEVmMoTSwJCcEuRiyWena8m32jN1Ds8eBcuSoQ=;
 b=b/gJg965z8wBeIkrX6BzMekO4xPFWOEmgMzQD7QiN5PdZp1mbYVkypAsyjgtlEqmoN66qTPHR
 oZpG6mxHC5LClOcrjHX4VdQ4dePR9nRU9eL7V/xexQAyp6VIpQflNdW
X-Developer-Key: i=mikhail.nezhinsky@gmail.com; a=ed25519;
 pk=GPXxywd0/I6QsnzylsA6w4lYLXfW18h5IFahcmpO55w=
X-Endpoint-Received: by B4 Relay for mikhail.nezhinsky@gmail.com/20261230 with auth_id=2051
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

fixp_linear_interpolate() overflows with tables of ntc_thermistor and of
the Samsung batteries. Patch 1 fixes the helper. Patch 2 corrects the
NCP18WM474 table, whose new values need patch 1.

The series crosses trees: fixp-arith.h has no MAINTAINERS entry of its
own, and its last changes went through Dmitry Torokhov. Guenter, could
you take both through hwmon, if Dmitry and Sebastian agree? Otherwise
patch 1 has to go in first.

AI agents found the problems and prepared the patches and this text.
Compile-tested only, not run on hardware.

---
Changes in v2:
- Move the notes on AI use and testing below "---" in both patches (Dmitry)
- No change to the code
- Patch 1: add Linus Walleij's Reviewed-by
- Link to v1: https://patch.msgid.link/20270101-ntc-wm474-v1-0-fee10c8b1ae1@gmail.com

---
Mikhail Nezhinsky (2):
      fixp-arith: Fix overflow in fixp_linear_interpolate()
      hwmon: (ntc_thermistor) Fix the ncpXXwm474 sensor table

 drivers/hwmon/ntc_thermistor.c | 66 +++++++++++++++++++++---------------------
 include/linux/fixp-arith.h     |  3 +-
 2 files changed, 35 insertions(+), 34 deletions(-)
---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20261230-ntc-wm474-96685282e5a1

Best regards,
--  
Mikhail Nezhinsky <mikhail.nezhinsky@gmail.com>

