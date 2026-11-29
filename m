From: Weidong Wang <weidongw@illinois.edu>
Date: Sat, 28 Nov 2026 21:17:49 -0600
Subject: [PATCH] power: supply: hwmon: reject writes that do not fit in an
 int
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-kbug-l100-v1-1-a175549834af@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAFyZC2sC/yXM0QpAMBSA4VfRubbaxoRXkQvmjIPQZlLy7obLr
 /7+CxxaQgdldIHFgxytS4CII9BDs/TIqAsGyWUmhMzZ1PqezYJzxovUmETlSqsMQr9ZNHR+r6r
 +7Xw7ot7fAdz3A1vSHJdtAAAA
X-Change-ID: 20261128-kbug-l100-094ff3585c56
To: Sebastian Reichel <sre@kernel.org>
Cc: Andrey Smirnov <andrew.smirnov@gmail.com>, 
 Guenter Roeck <linux@roeck-us.net>, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795922271; l=2518;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=2IG9qfrBHVY5zndSoWUsPmZPFy3E1SqQ/V8fB6MNPJk=;
 b=caJmUE7GYtR4qXuToBhNiF9BxVFtI9MP3Ds3Shb3p0Tz+hYwRvycABgeVz/wq0yXAQn7+55sc
 3KL1P3G/6SEBrF7/WDNeS7aJB+7LfwLz75sh8CmO962ady980Efac+U
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hwmon_attr_store() parses the user buffer with kstrtol() and passes the
resulting long to power_supply_hwmon_write(), which stores it in the int
member of union power_supply_propval before converting the unit:

	pspval.intval = val;

On 64-bit kernels a value outside the int range is silently truncated by
this assignment. For current and voltage attributes the following
check_mul_overflow() only sees the truncated value, and for temperature
attributes there is no check at all. Writing 4294967297 to in0_max, for
example, is accepted and sets VOLTAGE_MAX to 1000 uV instead of failing.

Return -EOVERFLOW, as the scaling overflow check already does, when the
value does not fit in an int.

The affected attributes are only writable by root and only exist for
supplies that mark the property writable.

Found by an automated code scan and confirmed by code inspection.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: e67d4dfc9ff1 ("power: supply: Add HWMON compatibility layer")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The range check is placed before the narrowing assignment so that it
covers all three sensor types. -EOVERFLOW was chosen to match the error
the existing check_mul_overflow() path already returns. Clamping to the
int range, as many hwmon drivers do for limits, would be an alternative;
I kept rejecting because this function already rejects on overflow.

On 32-bit long and int have the same width, so nothing changes there.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/power/supply/power_supply_hwmon.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/power/supply/power_supply_hwmon.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/power/supply/power_supply_hwmon.c b/drivers/power/supply/power_supply_hwmon.c
index 95245e6a6baa..f76cbd7a6da1 100644
--- a/drivers/power/supply/power_supply_hwmon.c
+++ b/drivers/power/supply/power_supply_hwmon.c
@@ -279,6 +279,9 @@ power_supply_hwmon_write(struct device *dev, enum hwmon_sensor_types type,
 	if (prop < 0)
 		return prop;
 
+	if (val < INT_MIN || val > INT_MAX)
+		return -EOVERFLOW;
+
 	pspval.intval = val;
 
 	switch (type) {

---
base-commit: f49a9afecd6d55842dab3f9b0ccb702d49db6654
change-id: 20261128-kbug-l100-094ff3585c56

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

