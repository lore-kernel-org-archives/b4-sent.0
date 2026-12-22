From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Tue, 22 Dec 2026 20:05:16 +0100
Subject: [PATCH v2 2/2] usb: typec: mux: ps883x: Fix unbalanced regulator
 disable on cleanup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-ps883x_probe_cleanup-v2-2-170db63202e2@oldschoolsolutions.biz>
References: <20261222-ps883x_probe_cleanup-v2-0-170db63202e2@oldschoolsolutions.biz>
In-Reply-To: <20261222-ps883x_probe_cleanup-v2-0-170db63202e2@oldschoolsolutions.biz>
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, 
 =?utf-8?q?Ram=C3=B3n_Jes=C3=BAs_Miranda_Hern=C3=A1ndez?= <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797966324; l=2126;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=0y5CCgy1J6ZqzwqKaVmVKi1+WLqIJdVEDliF7fEkVfQ=;
 b=eAAieGEM5HsNbcfhxGjkGG55cwkg2L71EJbJPq2/vPl62aYEIPg+zDy4cURPZAjHdCjAZo7Mt
 ecwrIye/dQ3Au8EjdhFQ0BtX2GH3Jl6Wg6eT8xET835HAyoNGCXTs9x
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer
off when not in use"), the retimer is put in reset and its supplies are
disabled at the end of probe, and again whenever it is not in use. The
probe error path and ps883x_retimer_remove(), however, still disable the
supplies unconditionally.

If probe fails after the retimer was powered off, or the driver is
unbound while the retimer is powered off, the supplies are disabled a
second time. The regulator core detects this and warns:

  unbalanced disables for ...

Use ps883x_reset() in the probe error path, which already does nothing
if the retimer is in reset. In remove(), keep the existing order of
asserting reset before disabling the clock, and only disable the
supplies if the retimer is not already powered off.

Fixes: b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer off when not in use")
Reviewed-by: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Acked-by: Heikki Krogerus <heikki.krogerus@linux.intel.com>
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/usb/typec/mux/ps883x.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/mux/ps883x.c b/drivers/usb/typec/mux/ps883x.c
index 7557905de7fa6..709172e061cef 100644
--- a/drivers/usb/typec/mux/ps883x.c
+++ b/drivers/usb/typec/mux/ps883x.c
@@ -569,8 +569,7 @@ static int ps883x_retimer_probe(struct i2c_client *client)
 err_clk_disable:
 	clk_disable_unprepare(retimer->xo_clk);
 err_vregs_disable:
-	gpiod_set_value(retimer->reset_gpio, 1);
-	ps883x_disable_vregs(retimer);
+	ps883x_reset(retimer);
 err_mux_put:
 	typec_mux_put(retimer->typec_mux);
 err_switch_put:
@@ -590,7 +589,9 @@ static void ps883x_retimer_remove(struct i2c_client *client)
 
 	clk_disable_unprepare(retimer->xo_clk);
 
-	ps883x_disable_vregs(retimer);
+	/* Already disabled by ps883x_reset() if the retimer is powered off */
+	if (!retimer->in_reset)
+		ps883x_disable_vregs(retimer);
 
 	typec_mux_put(retimer->typec_mux);
 	typec_switch_put(retimer->typec_switch);

-- 
2.53.0

