From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:06 +0530
Subject: [PATCH 1/2] media: i2c: hi846: Don't write controls when runtime
 PM fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-hi846-v1-1-77c9ee8d1cca@yahoo.com>
References: <20261213-aries-hi846-v1-0-77c9ee8d1cca@yahoo.com>
In-Reply-To: <20261213-aries-hi846-v1-0-77c9ee8d1cca@yahoo.com>
To: Martin Kepplinger-Novakovic <martink@posteo.de>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Martin Kepplinger <martin.kepplinger@puri.sm>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150785; l=980;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=aGG8yqW1OYCqsuWBxBBeh7jzprgWxJ+xTr32bYJ3YoI=;
 b=y30KVxzyswsCeTvSsEfHSYSq0ULhBTKdbsq82oqr3Jf9/XuOieB1viwT59Gh32olvy9U3SA4G
 zHatl1LNqI6BgyY6R2PQHn9oQ2+ACsoHtTqmPULknrn3XBG4TNUsPho
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When pm_runtime_get_if_in_use() returns an error other than -EAGAIN,
such as -EINVAL when runtime PM is disabled, the control is still
written to the sensor and the usage count is then dropped without having
been taken.

Return the error instead.

Fixes: 04fc06f6dc15 ("media: hi846: fix usage of pm_runtime_get_if_in_use()")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/media/i2c/hi846.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/drivers/media/i2c/hi846.c b/drivers/media/i2c/hi846.c
index 7ca899c80bfc..e11891ba3e98 100644
--- a/drivers/media/i2c/hi846.c
+++ b/drivers/media/i2c/hi846.c
@@ -1354,8 +1354,9 @@ static int hi846_set_ctrl(struct v4l2_ctrl *ctrl)
 	}
 
 	ret = pm_runtime_get_if_in_use(&client->dev);
-	if (!ret || ret == -EAGAIN)
-		return 0;
+	if (ret <= 0)
+		return ret == -EAGAIN ? 0 : ret;
+	ret = 0;
 
 	switch (ctrl->id) {
 	case V4L2_CID_ANALOGUE_GAIN:

-- 
2.56.1

