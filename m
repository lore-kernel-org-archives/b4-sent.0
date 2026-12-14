From: Hermes Wu <Hermes.wu@ite.com.tw>
Date: Mon, 14 Dec 2026 11:56:50 +0800
Subject: [PATCH v2 6/6] media: i2c: it6625: create debugfs files after the
 initial control update
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-upstream-it6625-link-freq-fix-v2-6-0054c464554d@ite.com.tw>
References: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
In-Reply-To: <20261214-upstream-it6625-link-freq-fix-v2-0-0054c464554d@ite.com.tw>
To: Hermes Wu <Hermes.Wu@ite.com.tw>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil+cisco@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Hermes Wu <Hermes.wu@ite.com.tw>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797220609; l=1761;
 i=Hermes.wu@ite.com.tw; s=20241230; h=from:subject:message-id;
 bh=eauOXlKPQs3mDHGGG15g1QHqAAdcoosZQEZPdVnnAeI=;
 b=FlN99hnwTjCDI4oFU6njs4EORdDTT44rcTZndgw1L7TeG33JiwxoRse3Ndotbc57VAYOeFMs8
 Doew+RkNK/hBz5fv5AiBRK0QEZdbA1UqusWgHhK3QL/i8BeYM9ieq/e
X-Developer-Key: i=Hermes.wu@ite.com.tw; a=ed25519;
 pk=qho5Dawp2WWj9CGyjtJ6/Y10xH8odjRdS6SXDaDAerU=
X-Endpoint-Received: by B4 Relay for Hermes.wu@ite.com.tw/20241230 with auth_id=310
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Probe creates the debugfs files before it reads the input state into
the controls. Reading an InfoFrame file first handles the pending
interrupts, and a 5V, video or audio change interrupt updates the same
controls. If such a read runs while probe is between reading the input
state and setting the controls, probe overwrites the newer values with
older ones. The interrupt has been handled by then, so nothing updates
the controls again until the next input change.

Create the debugfs files after the initial control update. The error
path already copes with files that were not created.

Fixes: 142e5f00bd57 ("media: i2c: add driver for ITE IT6625/IT6626")
Signed-off-by: Hermes Wu <Hermes.wu@ite.com.tw>
---
 drivers/media/i2c/it6625.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/it6625.c b/drivers/media/i2c/it6625.c
index e16629c9299a091771843be6c55c4e8eab4f81ce..62a1100b33667685c639d9fdcaa1410b30a61379 100644
--- a/drivers/media/i2c/it6625.c
+++ b/drivers/media/i2c/it6625.c
@@ -3096,8 +3096,6 @@ static int it6625_probe(struct i2c_client *client)
 		goto err_clean_state;
 	}
 
-	it6625_debugfs_init(it6625, client);
-
 	err = it6625_initial_setup(it6625);
 	if (err) {
 		dev_err_probe(it6625->dev, err, "failed initial hardware setup");
@@ -3110,6 +3108,12 @@ static int it6625_probe(struct i2c_client *client)
 		goto err_clean_debugfs;
 	}
 
+	/*
+	 * After the initial control update: an InfoFrame read handles pending
+	 * interrupts, which update the same controls.
+	 */
+	it6625_debugfs_init(it6625, client);
+
 	err = v4l2_async_register_subdev(sd);
 	if (err < 0) {
 		dev_err(it6625->dev, "%s %d err=%d", __func__, __LINE__, err);

-- 
2.34.1

