From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 16:07:27 -0600
Subject: [PATCH] iio: light: rpr0521: Drop runtime PM reference on enable
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l3371-v1-1-d0964f98d107@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAB9GLGsC/yXMTQ5AMBBA4avIrDXpT0q4ilhQg0GQVkUivbti+
 S3eu8GhJXRQJjdYPMnRtkaINAEzNuuAjLpokFxmQkrF5tYPbFEqF0xzbVRnsgJ5ATHYLfZ0fbO
 q/u18O6E53gOE8ADk+9QQbgAAAA==
X-Change-ID: 20261223-kbug-l3371-505c3dc69e09
To: Jonathan Cameron <jic23@kernel.org>
Cc: David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, Daniel Baluta <daniel.baluta@nxp.com>, 
 linux-iio@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798063647; l=2004;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=fJ8qV2jtLNfyZqHg62p6q0ojxkMLBMKhd+lKfM51E5o=;
 b=QYnvXOc03AvKtTyQZH+jGWgY0ntfjN65wyP9uGloHQkOEhVx74zPqHLEg7CFflsGedx30qoW/
 1Xwj7x9IzyVC7sPJQgXhIxiy6txuzCGYfNjIUcLihqy7Uy4Ks2deX3X
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rpr0521_set_power_state() returns the error of rpr0521_als_enable() or
rpr0521_pxs_enable() while still holding the runtime PM usage reference
it took, and the callers do not drop it either, so the sensor no longer
runtime suspends. Drop the reference on both error paths.

Found by a static analysis tool.

Fixes: 484c314b90ae ("iio: light: rpr0521 on-off sequence change for CONFIG_PM")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Based on fixes-togreg; conflicts with 1db85726b2e8 in linux-next, which
de-indents the same block. The resolution is the same two puts.

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/iio/light/rpr0521.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/iio/light/rpr0521.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/iio/light/rpr0521.c b/drivers/iio/light/rpr0521.c
index 7d82efc31f3a..4d55fccbe645 100644
--- a/drivers/iio/light/rpr0521.c
+++ b/drivers/iio/light/rpr0521.c
@@ -372,15 +372,19 @@ static int rpr0521_set_power_state(struct rpr0521_data *data, bool on,
 		/* If _resume() was not called, enable measurement now. */
 		if (data->als_ps_need_en) {
 			ret = rpr0521_als_enable(data, RPR0521_MODE_ALS_ENABLE);
-			if (ret)
+			if (ret) {
+				pm_runtime_put_autosuspend(&data->client->dev);
 				return ret;
+			}
 			data->als_ps_need_en = false;
 		}
 
 		if (data->pxs_ps_need_en) {
 			ret = rpr0521_pxs_enable(data, RPR0521_MODE_PXS_ENABLE);
-			if (ret)
+			if (ret) {
+				pm_runtime_put_autosuspend(&data->client->dev);
 				return ret;
+			}
 			data->pxs_ps_need_en = false;
 		}
 	}

---
base-commit: 440601bacbd62b066707d2ed517be311be9874d0
change-id: 20261223-kbug-l3371-505c3dc69e09

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

