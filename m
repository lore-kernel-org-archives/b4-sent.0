From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 06 Dec 2026 19:03:42 -0600
Subject: [PATCH] hwmon: (aspeed-g6-pwm-tach) Clamp duty cycle before
 scaling by clk_rate
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-l1991-v1-1-ead3dca0b25b@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAO0FFmsC/yXMQQ5AMBBA0avIrDXRCU3qKmJBjRoEaRGJ9O6K5
 Vv8f4Mnx+ShTG5wdLLndYmQaQJmaBZLgrtowAyVxEyJqT2smKXWUpiiwAZVp3SOEIPNUc/XN6v
 q3/5oRzL7e4AQHlLixn5uAAAA
X-Change-ID: 20261206-kbug-l1991-c552a26d6942
To: Guenter Roeck <linux@roeck-us.net>
Cc: Joel Stanley <joel@jms.id.au>, 
 Andrew Jeffery <andrew@codeconstruct.com.au>, 
 Ryan Chen <ryan_chen@aspeedtech.com>, 
 Billy Tsai <billy_tsai@aspeedtech.com>, linux-hwmon@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-aspeed@lists.ozlabs.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796605421; l=1891;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=8W3ht/WAOXE2BwiEvcM0NJq1rr7c3CzD37Dt3Qql1LE=;
 b=OM9Scf4pUfMpDyBWc/37b4zqJc+rOTJCOasaccWRdzw9Gz5ujpGK4JJ5YeNIwaMeE0scW6jUh
 OTuGZRi7jQJCawYYerVk5kDvpnrQpeYSPjMhdnj6wArvb4PG6QDoSP6
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

aspeed_pwm_apply() limits the period to ULLONG_MAX / clk_rate so that
the multiplication by clk_rate cannot overflow, but multiplies the
unclamped duty cycle by clk_rate. For a very long period and duty cycle
the product wraps and a wrong duty point is programmed instead of 100%.

Clamp the duty cycle to the limited period before the multiplication.

Found by a static analysis tool.

Fixes: 7e1449cd15d1 ("hwmon: (aspeed-g6-pwm-tacho): Support for ASPEED g6 PWM/Fan tach")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/hwmon/aspeed-g6-pwm-tach.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/hwmon/aspeed-g6-pwm-tach.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/hwmon/aspeed-g6-pwm-tach.c b/drivers/hwmon/aspeed-g6-pwm-tach.c
index f07c9a036b69..0d3e10b34a80 100644
--- a/drivers/hwmon/aspeed-g6-pwm-tach.c
+++ b/drivers/hwmon/aspeed-g6-pwm-tach.c
@@ -220,7 +220,7 @@ static int aspeed_pwm_apply(struct pwm_chip *chip, struct pwm_device *pwm,
 	dev_dbg(pwmchip_parent(chip), "clk source: %ld div_h %lld, div_l : %lld\n",
 		priv->clk_rate, div_h, div_l);
 	/* duty_pt = duty_cycle * (PERIOD + 1) / period */
-	duty_pt = div64_u64(state->duty_cycle * priv->clk_rate,
+	duty_pt = div64_u64(min(state->duty_cycle, expect_period) * priv->clk_rate,
 			    (u64)NSEC_PER_SEC * (div_l + 1) << div_h);
 	dev_dbg(pwmchip_parent(chip), "duty_cycle = %lld, duty_pt = %d\n",
 		state->duty_cycle, duty_pt);

---
base-commit: ba86a5f96928105041c094242c449a3a92c5ee40
change-id: 20261206-kbug-l1991-c552a26d6942

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

