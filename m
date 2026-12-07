From: =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
Date: Mon, 07 Dec 2026 13:39:21 +0100
Subject: [PATCH v8 01/10] units: Add MICROVOLT_PER_MILLIVOLT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261207-axp192-v8-1-26fc6a4890b4@gmail.com>
References: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
In-Reply-To: <20261207-axp192-v8-0-26fc6a4890b4@gmail.com>
To: Jonathan Cameron <jic23@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Sebastian Reichel <sre@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Mark Brown <broonie@kernel.org>, 
 Dmitry Torokhov <dmitry.torokhov@gmail.com>, Lee Jones <lee@kernel.org>
Cc: devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, linux-input@vger.kernel.org, mfd@lists.linux.dev, 
 Aidan MacDonald <aidanmacdonald.0x0@gmail.com>, 
 Alex Bee <knaerzche@gmail.com>, 
 Andy Shevchenko <andriy.shevchenko@intel.com>, 
 =?utf-8?q?Moln=C3=A1r_M=C3=A1t=C3=A9?= <r4nd3l8888@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796647162; l=857;
 i=r4nd3l8888@gmail.com; s=20261206; h=from:subject:message-id;
 bh=rCeYLUROjo1O1bOUBBp+3+TEaWBx4QrLR/3Se/p+8FM=;
 b=pXNKX5DvNUcDKUT6gKhzjA+B4kM2X9cJf5uPlMKZZTZjm0QfcqYxKVb38gCjb1XaXrDE5QpmN
 j+zvgz2SvLtDcfta5xjxKUJaaUaSjMpF+SN+8CVG7Nq5GnP2QMYSqdd
X-Developer-Key: i=r4nd3l8888@gmail.com; a=ed25519;
 pk=o0eaP3d+Tu4uOuWOIB+3z9PU2PVp44IJx39jgd4q4F4=
X-Endpoint-Received: by B4 Relay for r4nd3l8888@gmail.com/20261206 with auth_id=1775
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a multiplier for converting millivolts to microvolts, next to the
existing power and energy multipliers. IIO voltage channels report
millivolts while the power supply class works in microvolts, so drivers
bridging the two keep open-coding the factor of 1000.

Suggested-by: Andy Shevchenko <andriy.shevchenko@intel.com>
Signed-off-by: Molnár Máté <r4nd3l8888@gmail.com>
---
 include/linux/units.h | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/include/linux/units.h b/include/linux/units.h
index c6d789886..bdb8d1545 100644
--- a/include/linux/units.h
+++ b/include/linux/units.h
@@ -57,6 +57,8 @@
 #define MICROWATT_PER_MILLIWATT	1000UL
 #define MICROWATT_PER_WATT	1000000UL
 
+#define MICROVOLT_PER_MILLIVOLT	1000UL
+
 #define MICROJOULE_PER_JOULE	1000000UL
 #define NANOJOULE_PER_JOULE	1000000000UL
 

-- 
2.43.0

