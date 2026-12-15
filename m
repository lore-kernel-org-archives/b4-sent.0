From: Sourajyoti Basak <wiz28@protonmail.com>
Date: Tue, 15 Dec 2026 11:55:03 +0530
Subject: [PATCH] platform/x86: ideapad-laptop: Add IdeaPad 3 15ALC6 Ub to
 DYTC v4 list
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-ideapad-dytc-82ku-v1-1-5a52436d6cef@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqEMAxA0atI1lOwFYt4lWEWsYkaBUdaK4p4d
 6su3+L/AwJ74QB1doDnVYL8pwT9ycD1OHWshJLB5MZqo8tExhlJ0b44VZkxKkJLZVvltkCG1M2
 eW9me5/f3OsRmYLfcIzjPC6iPlj91AAAA
X-Change-ID: 20261215-ideapad-dytc-82ku-da6d5f8063ae
To: Ike Panhc <ikepanhc@gmail.com>, 
 Mark Pearson <mpearson-lenovo@squebb.ca>, 
 "Derek J. Clark" <derekjohn.clark@gmail.com>, Rong Zhang <i@rong.moe>, 
 Hans de Goede <hansg@kernel.org>, 
 =?utf-8?q?Ilpo_J=C3=A4rvinen?= <ilpo.jarvinen@linux.intel.com>
Cc: platform-driver-x86@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Sourajyoti Basak <wiz28@protonmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2836; i=wiz28@protonmail.com;
 h=from:subject:message-id; bh=XWUL2uejvO6mWjM/SXwINOi164MFy5TKHX1mnlIZvQM=;
 b=owEBbQKS/ZANAwAKAVFIHiywO/RaAcsmYgBrIN1EdGrpFtVQI38kd2gaf0kIZISuU3rB64B80
 Vft5xquM6+JAjMEAAEKAB0WIQQgHAwNVCJBw6uKChlRSB4ssDv0WgUCayDdRAAKCRBRSB4ssDv0
 Wv7gD/4gIjifP065vt2W8dkD2zMYxH6P7qX2EpLELG5J71Z/PV8S7m6VnK/hSS1JhmbDft8gjVP
 Q0NSangTQScu/5gpkix2JbuZbDf6rrDNc9KQTGXPQrdUu37p+XgQX1t4+ONZDBgCkqDAM0hSALc
 5Ec18UDLXMnibw+gjjK4lq62+Rxxzf7ugFyhyloa61iYqRzyyBuOze23VX3F1ThGTDsHvOBHbg8
 sniH1RmDkpKeLFqCfZifUfwWlu1o3Ukrzn+3on9+AXrcTQJpT6wNfJPku5b0+GdWQ0bubznceWo
 JI2N7fjCGW4agDqmhtxq3nvDpyPzF/lxwsc3GZVIcH22FRZTt84KBucRk26FTPFbYW2+CfjQuat
 PUxlUoRR7pet+BegXjfIuty4fi93dAbX8nK+8iffUPBw+jZ6io23dFdIyh+4+sDmgfPDNrjBhQX
 I40B8xmP+CuXIYaHp/HbyANWbbatL7JOZAzxAOLHtiGPKNQyqols587p+0CLlKhZtWB7YvSTg0Q
 eAy6S4EGNI/ge8hULde1xzxs4RbP6XvJLwKvxTnboUAs60IyHerNJy4G3dRqt28yqKzRzJ07M0t
 nR7J/PZ+LI3f4xLSLJ58j20cPHw+QpNB9lYm2KaeGAjsQA3rJzzjuaMRFehUrg6OE/nHv7uA9KZ
 FVmugmW4DX+ANvA==
X-Developer-Key: i=wiz28@protonmail.com; a=openpgp;
 fpr=201C0C0D542241C3AB8A0A1951481E2CB03BF45A
X-Endpoint-Received: by B4 Relay for wiz28@protonmail.com/default with auth_id=1862
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The IdeaPad 3 15ALC6 Ub (82KU) implements DYTC version 4, but it is not
in ideapad_dytc_v4_allow_table, so no platform profile is registered
unless ideapad_laptop.allow_v4_dytc=Y is passed. Without it the driver
logs "DYTC_VERSION 4 support may not work" and desktop tools report that
power profiles are not supported.

Add the machine to the allow table. Match on the product version so that
only the tested variant is covered.

With the parameter set on 7.4-rc6, the same all-core load under
low-power, balanced and performance settled at about 14, 17 and 24 W
package power, with the fan levelling off at 2800, 3200 and 3800 RPM.

Tested with the for-next driver built as a module against 7.4-rc6 on
BIOS GLCN68WW: with this change the three profiles appear without the
parameter.

An AI assistant (Claude) helped write the test script and
draft this message.

Signed-off-by: Sourajyoti Basak <wiz28@protonmail.com>
---
Details of the load test mentioned in the commit message: all cores
loaded for 150 s per profile, on AC power, after 60 s of idle, one run
each. Averages over the last minute:

  profile      clock     package  CPU temp  fan
  low-power    2.85 GHz  14 W     61 C      2800 RPM
  balanced     3.03 GHz  17 W     66 C      3200 RPM
  performance  3.42 GHz  24 W     76 C      3800 RPM

With this patch and without the parameter, Fn+Q switches profiles, the
selected profile is kept across suspend to RAM, and switching works
after resume.

Other 15ALC6 owners report needing the same parameter:
https://discuss.cachyos.org/t/lenovo-ideapad-3-15alc6-power-profiles-unavailable-until-adding-ideapad-laptop-allow-v4-dytc-y/32862

I only have the Ub variant, so I have limited the match to it. If
someone with the other variant can confirm with their DMI strings, it
could be broadened.

Independent of my pending battery series:
https://patch.msgid.link/20261213-ideapad-battery-temp-v1-0-af629d1e50ba@protonmail.com
---
 drivers/platform/x86/lenovo/ideapad-laptop.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/platform/x86/lenovo/ideapad-laptop.c b/drivers/platform/x86/lenovo/ideapad-laptop.c
index a28e7f8df..feaff5eb4 100644
--- a/drivers/platform/x86/lenovo/ideapad-laptop.c
+++ b/drivers/platform/x86/lenovo/ideapad-laptop.c
@@ -1187,6 +1187,13 @@ static const struct dmi_system_id ideapad_dytc_v4_allow_table[] = {
 			DMI_MATCH(DMI_PRODUCT_VERSION, "V14 G2 ITL")
 		}
 	},
+	{
+		/* Ideapad 3 15ALC6 Ub */
+		.matches = {
+			DMI_MATCH(DMI_SYS_VENDOR, "LENOVO"),
+			DMI_MATCH(DMI_PRODUCT_VERSION, "IdeaPad 3 15ALC6 Ub")
+		}
+	},
 	{}
 };
 

---
base-commit: 08682ae9f796869bd78bb579e5b56d05ff2aca34
change-id: 20261215-ideapad-dytc-82ku-da6d5f8063ae

Best regards,
--  
Sourajyoti Basak <wiz28@protonmail.com>

