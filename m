From: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
Date: Sat, 12 Dec 2026 21:28:10 +0100
Subject: [PATCH] usb: typec: mux: ps883x: add VDDIO stabilizing delay on
 power-up
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ps883x_vddio_delay-v1-1-95b2f8c7814f@oldschoolsolutions.biz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBA0avErBN0opi6SoRITjUQFgphRHdPW
 r7F/w8kjsIJhuqByJckOUKBqSuYNxdWVuKLATV2Bg2qMxE12V7ey2E97+5WrdOEszPUk4YSnpE
 Xyf90nN73A8ghHFNkAAAA
X-Change-ID: 20261212-ps883x_vddio_delay-5a082ca18980
To: Heikki Krogerus <heikki.krogerus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
Cc: linux-usb@vger.kernel.org, Josh Pozzolo <sweatshopking@gmail.com>, 
 Ramon Jesus Miranda <ramonjesusmiranda@gmail.com>, 
 Jens Glathe <jens.glathe@oldschoolsolutions.biz>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797107293; l=2993;
 i=jens.glathe@oldschoolsolutions.biz; s=20240919; h=from:subject:message-id;
 bh=VdK+Nry8MTKUVmpejVhHBUTh2ZU4VDDnnxhGdZmYmEg=;
 b=NbBPsWlfddFhLNQIyM5gaFZh3nFqThk2FjpCzKNZc38LzZLIAMOGZqWGkbV4mEyZJUqXupE+/
 jbG7Vi6Tk28Dz841/hDVH7S6pK+qbgkrov1YOEYn4WWCNV5B2G21Arc
X-Developer-Key: i=jens.glathe@oldschoolsolutions.biz; a=ed25519;
 pk=JcRJqJc/y8LsxOlPakALD3juGfOKmFBWtO+GfELMJVg=
X-Endpoint-Received: by B4 Relay for jens.glathe@oldschoolsolutions.biz/20240919 with auth_id=216
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer
off when not in use"), ps883x_configure() powers the retimer back up
when a Type-C event arrives while it is in reset. Unlike probe, that
path releases reset immediately after enabling the VDD IO supply,
without the stabilizing pre-delay that probe waits before deasserting
reset.

Factor the reset-release sequence out into ps883x_release_reset() and
use it in both ps883x_retimer_probe() and ps883x_configure(), using
msleep(20) rather than usleep_range(4000, 14000) since a tight wakeup
is not needed here. The delay is only taken when bringing the retimer
out of reset after inactivity.

Thanks to Josh Pozzolo (sweatshopking) for investigating the PS8830
power-up timing on the Surface Pro 11 and suggesting adding the VDD IO
stabilizing delay on the runtime power-up path.

Link: https://github.com/dwhinham/archiso-aarch64-sp11/issues/42
Fixes: b38fa168a848 ("usb: typec: mux: ps883x: Power the retimer off when not in use")
Suggested-by: Josh Pozzolo <sweatshopking@gmail.com>
Signed-off-by: Jens Glathe <jens.glathe@oldschoolsolutions.biz>
---
 drivers/usb/typec/mux/ps883x.c | 25 ++++++++++++++-----------
 1 file changed, 14 insertions(+), 11 deletions(-)

diff --git a/drivers/usb/typec/mux/ps883x.c b/drivers/usb/typec/mux/ps883x.c
index 66072a08d3bde..9c0a78e19546e 100644
--- a/drivers/usb/typec/mux/ps883x.c
+++ b/drivers/usb/typec/mux/ps883x.c
@@ -174,6 +174,18 @@ static void ps883x_reset(struct ps883x_retimer *retimer)
 	retimer->in_reset = true;
 }
 
+/* Must be called with the vregs enabled and the reset line asserted */
+static void ps883x_release_reset(struct ps883x_retimer *retimer)
+{
+	/* Let VDD IO stabilize before releasing reset */
+	msleep(20);
+
+	gpiod_set_value(retimer->reset_gpio, 0);
+
+	/* firmware initialization delay */
+	msleep(60);
+}
+
 static int ps883x_configure(struct ps883x_retimer *retimer, int cfg0,
 			    int cfg1, int cfg2, bool reset)
 {
@@ -189,10 +201,7 @@ static int ps883x_configure(struct ps883x_retimer *retimer, int cfg0,
 		if (ret)
 			return ret;
 
-		gpiod_set_value(retimer->reset_gpio, 0);
-
-		/* firmware initialization delay */
-		msleep(60);
+		ps883x_release_reset(retimer);
 
 		retimer->in_reset = false;
 	}
@@ -480,13 +489,7 @@ static int ps883x_retimer_probe(struct i2c_client *client)
 	} else {
 		gpiod_direction_output(retimer->reset_gpio, 1);
 
-		/* VDD IO supply enable to reset release delay */
-		usleep_range(4000, 14000);
-
-		gpiod_set_value(retimer->reset_gpio, 0);
-
-		/* firmware initialization delay */
-		msleep(60);
+		ps883x_release_reset(retimer);
 
 		/* make sure device is accessible */
 		ret = regmap_read(retimer->regmap, REG_USB_PORT_CONN_STATUS_0,

---
base-commit: 8b0d3307bcb1d241f4efba7b8ccb35c76b533f6a
change-id: 20261212-ps883x_vddio_delay-5a082ca18980

Best regards,
-- 
Jens Glathe <jens.glathe@oldschoolsolutions.biz>

