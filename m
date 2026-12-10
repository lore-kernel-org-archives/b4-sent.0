From: Suyuan Wang <shyckless@gmail.com>
Date: Thu, 10 Dec 2026 14:58:27 +0000
Subject: [PATCH 1/2] media: i2c: alvium: Put the endpoint fwnode after
 parsing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-alvium-ep-v1-1-62c4dfbc2289@gmail.com>
References: <20261210-alvium-ep-v1-0-62c4dfbc2289@gmail.com>
In-Reply-To: <20261210-alvium-ep-v1-0-62c4dfbc2289@gmail.com>
To: tomm.merciai@gmail.com, mchehab@kernel.org, mhecht73@gmail.com
Cc: hverkuil@kernel.org, linux-kernel@vger.kernel.org, 
 sakari.ailus@linux.intel.com, linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796914707; l=1086;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=iEJXgSwLo9mbfz4kLKOz4Q5k129jeeHsZal6kjBpYPI=;
 b=gQ407HABVDOoB1oxhP2ltug//ezdkVFvmTZEa/ceKu3GXcJic8pilzCcer0JReSLf19YP+a8P
 XoRrZanocc4AdA8Kg+K0D3753A6R0qCwG8otZA/Qp4OSUmqCieJkdOX
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

alvium_get_dt_data() gets the endpoint with
fwnode_graph_get_endpoint_by_id(), which returns a reference. The
reference is dropped on the error path, but not when parsing succeeds,
so every successful probe leaks it.

The endpoint is not used after v4l2_fwnode_endpoint_alloc_parse(), so
put it before returning on success too.

Found with a static analysis tool and checked by hand.

Fixes: 0a7af872915e ("media: i2c: Add support for alvium camera")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
 drivers/media/i2c/alvium-csi2.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/media/i2c/alvium-csi2.c b/drivers/media/i2c/alvium-csi2.c
index 1fc8c5e8c86b..fa6fa342130b 100644
--- a/drivers/media/i2c/alvium-csi2.c
+++ b/drivers/media/i2c/alvium-csi2.c
@@ -2364,6 +2364,8 @@ static int alvium_get_dt_data(struct alvium_dev *alvium)
 		goto error_out;
 	}
 
+	fwnode_handle_put(endpoint);
+
 	return 0;
 
 error_out:

-- 
2.34.1

