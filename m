From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Sun, 13 Dec 2026 17:06:00 +0100
Subject: [PATCH 2/2] usb: typec: mux: ps883x: Fix unbalanced regulator
 disable on cleanup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-ps883x_probe_cleanup-v1-2-83df7f615fa8@oldschoolsolutions.biz>
References: <20261213-ps883x_probe_cleanup-v1-0-83df7f615fa8@oldschoolsolutions.biz>
In-Reply-To: <20261213-ps883x_probe_cleanup-v1-0-83df7f615fa8@oldschoolsolutions.biz>
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, 
 =?utf-8?q?Ram=C3=B3n_Jes=C3=BAs_Miranda_Hern=C3=A1ndez?= <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797177974; l=2004;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=2rtipYvttlczeixeoh7auP/tC2nmlJfRlatrLWG4Txg=;
 b=cap43KusS6xguY3RtxC/7QyEJa85GG1VKCHT58Rv2iSiiMkNsbui3ph50126bfD2dbgOyAnNR
 qJXIvCS23EaDDYZBon/TP0iZkRfuEnO9q3Vl7GHLz2Vhz6j7BJFy1Jh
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
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/usb/typec/mux/ps883x.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/usb/typec/mux/ps883x.c b/drivers/usb/typec/mux/ps883x.c
index 5c5ab3b26b80c..94e57eb4b208f 100644
--- a/drivers/usb/typec/mux/ps883x.c
+++ b/drivers/usb/typec/mux/ps883x.c
@@ -532,8 +532,7 @@ static int ps883x_retimer_probe(struct i2c_client *client)
 err_clk_disable:
 	clk_disable_unprepare(retimer->xo_clk);
 err_vregs_disable:
-	gpiod_set_value(retimer->reset_gpio, 1);
-	ps883x_disable_vregs(retimer);
+	ps883x_reset(retimer);
 err_mux_put:
 	typec_mux_put(retimer->typec_mux);
 err_switch_put:
@@ -553,7 +552,9 @@ static void ps883x_retimer_remove(struct i2c_client *client)
 
 	clk_disable_unprepare(retimer->xo_clk);
 
-	ps883x_disable_vregs(retimer);
+	/* Already disabled by ps883x_reset() if the retimer is powered off */
+	if (!retimer->in_reset)
+		ps883x_disable_vregs(retimer);
 
 	typec_mux_put(retimer->typec_mux);
 	typec_switch_put(retimer->typec_switch);

-- 
2.53.0

