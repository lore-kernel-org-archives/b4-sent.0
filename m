From: Peter Favrholdt <linux@how.dk>
Date: Sun, 27 Dec 2026 16:21:21 +0100
Subject: [PATCH 5/6] platform/lenovo: wmi-gamezone: Probe thermal mode when
 SmartFan version query returns 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lenovo-arm64-83sr-v1-5-8e873b6646fc@how.dk>
References: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
In-Reply-To: <20261227-lenovo-arm64-83sr-v1-0-8e873b6646fc@how.dk>
To: Sergio Melas <sergiomelas@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>, 
 Ike Panhc <ikepanhc@gmail.com>, 
 Henrique de Moraes Holschuh <hmh@hmh.eng.br>, 
 Jackie Dong <xy-jackie@139.com>, Dave Carey <carvsdriver@gmail.com>
Cc: linux-hwmon@vger.kernel.org, linux-doc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, platform-driver-x86@vger.kernel.org, 
 ibm-acpi-devel@lists.sourceforge.net, Peter Favrholdt <linux@how.dk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798384877; l=1834;
 i=linux@how.dk; s=20261224; h=from:subject:message-id;
 bh=ZhvDleYLOH0KaesdcIVlYGiO8PPPzFLtohqAMKTE/FY=;
 b=3ExDcRBFTpYSWpdgRRovFykwftS+Xo8nKGiLo2IoRI/KAa0gGihCOIqjXCbVAcl6qsgjJlsWB
 y6wYMKDVwI9B6zqsCcjNZOacOfr9Xi4fnVm6FrRK5etx7TvqBWjCcit
X-Developer-Key: i=linux@how.dk; a=ed25519;
 pk=cbkfs6tFdODedO7bUx/BY9J8nSjRKU9ajNzIcwblsC8=
X-Endpoint-Received: by B4 Relay for linux@how.dk/20261224 with auth_id=1987
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Lenovo Yoga Pro 9 15N1X11 (83SR), GZFD.WMAA stubs method 0x2B
(LWMI_GZ_METHOD_ID_SMARTFAN_SUP) to Return (Zero) even though methods
0x2C (SMARTFAN_SET) and 0x2D (SMARTFAN_GET) are fully implemented and
backed by the embedded controller thermal mode register.

When SMARTFAN_SUP returns a version < 1, probe lwmi_gz_thermal_mode_get()
and register the low-power, balanced, and performance platform profiles
if a valid quiet/balanced/performance mode is returned, while keeping the
custom profile gated behind profile_support_ver >= 1.

Signed-off-by: Peter Favrholdt <linux@how.dk>
---
 drivers/platform/lenovo/wmi-gamezone.c | 14 +++++++++++---
 1 file changed, 11 insertions(+), 3 deletions(-)

diff --git a/drivers/platform/lenovo/wmi-gamezone.c b/drivers/platform/lenovo/wmi-gamezone.c
index 94a57b0160..cb6d2ac053 100644
--- a/drivers/platform/lenovo/wmi-gamezone.c
+++ b/drivers/platform/lenovo/wmi-gamezone.c
@@ -331,13 +331,21 @@ static int lwmi_gz_platform_profile_probe(void *drvdata, unsigned long *choices)
 	if (ret)
 		return ret;
 
-	if (profile_support_ver < 1)
-		return -ENODEV;
+	if (profile_support_ver < 1) {
+		enum thermal_mode mode;
+
+		ret = lwmi_gz_thermal_mode_get(priv->wdev, &mode);
+		if (ret || (mode != LWMI_GZ_THERMAL_MODE_QUIET &&
+			    mode != LWMI_GZ_THERMAL_MODE_BALANCED &&
+			    mode != LWMI_GZ_THERMAL_MODE_PERFORMANCE))
+			return -ENODEV;
+	}
 
 	set_bit(PLATFORM_PROFILE_LOW_POWER, choices);
 	set_bit(PLATFORM_PROFILE_BALANCED, choices);
 	set_bit(PLATFORM_PROFILE_PERFORMANCE, choices);
-	set_bit(PLATFORM_PROFILE_CUSTOM, choices);
+	if (profile_support_ver >= 1)
+		set_bit(PLATFORM_PROFILE_CUSTOM, choices);
 
 	priv->extreme_supported = lwmi_gz_extreme_supported(profile_support_ver);
 	if (priv->extreme_supported)

-- 
2.55.0

