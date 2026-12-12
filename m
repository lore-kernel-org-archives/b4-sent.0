From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 12:35:52 +0000
Subject: [PATCH 6.18.y] hwmon: (pmbus/core) honor vrm_version in
 pmbus_data2reg_vid()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-pmbus-618-v1-1-61745785de37@certik.com>
X-B4-Tracking: v=1; b=H4sIAKg/HWsC/z2NSw7CMAwFr1J5jUvjRShcBbHIx6VBkFRxi0BV7
 04CEssZPc1bQTgHFjg1K2R+BgkpFlC7Btxo4pUx+MJAHWlFinB62EVQqx65G5zXZLw7HqDsp8x
 DeH1bZ9Ct6ts3XH5eFntjN9dQXVojjDab6MaqhKOfU7pj9fv/AWzbB5/Ip3afAAAA
X-Change-ID: 20261212-pmbus-618-e0fcd62adc97
To: stable@vger.kernel.org
Cc: Abdurrahman Hussain <abdurrahman@nexthop.ai>, 
 Guenter Roeck <linux@roeck-us.net>, linux-hwmon@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797078952; l=3209;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=53FiTDcTtOR737F1zUGJBfABmfYLRY64urDO7Bv3hmQ=;
 b=asIhaB8xw2gnNFT4daE5Mnd+Rlnm7HJikWebtIl00ndeRNHw+KxqICw82OQl2Wv858U59ap3S
 e4sPW8yxA06BzoD+XmunhOZdg5Daqu8YcdlQsJSqzJl+9wyWOlILCE0
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Abdurrahman Hussain <abdurrahman@nexthop.ai>

commit 828cd614e2af053ca5e1d6da767bbd8a1b5cabfb upstream.

pmbus_data2reg_vid() hardcoded the VR11 encoding regardless of the
vrm_version configured by the driver, while pmbus_reg2data_vid()
already switched on it. Any driver that selects a non-VR11 VID mode
and exposes a regulator (or hwmon vout setter) sent dangerously
wrong codes to PMBUS_VOUT_COMMAND -- e.g. an nvidia195mv part asked
for 200 mV got the VR11 clamp to 500 mV encoded as 0xB2, which the
chip interprets as 1080 mV.

Mirror pmbus_reg2data_vid() so writes round-trip with reads.

Signed-off-by: Abdurrahman Hussain <abdurrahman@nexthop.ai>
Assisted-by: Claude:claude-opus-4-7 [Claude Code]
Link: https://lore.kernel.org/r/20260620-pmbus-data2reg-vid-v1-1-5518030432c4@nexthop.ai
Fixes: 068c227056b92 ("hwmon: (pmbus) Add support for VR12")
Fixes: d4977c083aeb2 ("hwmon: (pmbus) Add support for Intel VID protocol VR13")
Fixes: 9d72340b6ade9 ("hwmon: (pmbus/core) Add support for Intel IMVP9 and AMD 6.25mV modes")
Fixes: 969a4ec86ca5f ("hwmon: (pmbus/core) Add support for NVIDIA nvidia195mv mode")
Signed-off-by: Guenter Roeck <linux@roeck-us.net>
[ adapted to 6.18.y: omit the unsupported nvidia195mv encoding ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.18.y doesn't have the nvidia195mv VID mode, so that case is left
out; the other encodings are upstream's.

Tested on v6.18.67: allmodconfig W=1 build of
drivers/hwmon/pmbus/pmbus_core.o, base vs patched, no new warnings.
Boots under QEMU/KVM; no PMBus device was present, so the VID
conversion itself is build-only.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/hwmon/pmbus/pmbus_core.c | 21 ++++++++++++++++++---
 1 file changed, 18 insertions(+), 3 deletions(-)

diff --git a/drivers/hwmon/pmbus/pmbus_core.c b/drivers/hwmon/pmbus/pmbus_core.c
index acab5fdf108e7..033742dce4740 100644
--- a/drivers/hwmon/pmbus/pmbus_core.c
+++ b/drivers/hwmon/pmbus/pmbus_core.c
@@ -1090,9 +1090,24 @@ static u16 pmbus_data2reg_direct(struct pmbus_data *data,
 static u16 pmbus_data2reg_vid(struct pmbus_data *data,
 			      struct pmbus_sensor *sensor, s64 val)
 {
-	val = clamp_val(val, 500, 1600);
-
-	return 2 + DIV_ROUND_CLOSEST_ULL((1600LL - val) * 100LL, 625);
+	switch (data->info->vrm_version[sensor->page]) {
+	case vr12:
+		val = clamp_val(val, 250, 1520);
+		return 1 + DIV_ROUND_CLOSEST_ULL(val - 250, 5);
+	case vr13:
+		val = clamp_val(val, 500, 3040);
+		return 1 + DIV_ROUND_CLOSEST_ULL(val - 500, 10);
+	case imvp9:
+		val = clamp_val(val, 200, 2740);
+		return 1 + DIV_ROUND_CLOSEST_ULL(val - 200, 10);
+	case amd625mv:
+		val = clamp_val(val, 200, 1550);
+		return DIV_ROUND_CLOSEST_ULL((1550LL - val) * 100LL, 625);
+	case vr11:
+	default:
+		val = clamp_val(val, 500, 1600);
+		return 2 + DIV_ROUND_CLOSEST_ULL((1600LL - val) * 100LL, 625);
+	}
 }
 
 static u16 pmbus_data2reg(struct pmbus_data *data,

---
base-commit: 18432203ad73e7a43af5a25973d8c8f0746a8121
change-id: 20261212-pmbus-618-e0fcd62adc97

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

