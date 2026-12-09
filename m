From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 14:00:03 +0000
Subject: [PATCH] crypto: rockchip - Don't unmap the destination if mapping
 it failed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-rockchip-sgs-unmap-v1-1-602cfb0bef93@gmail.com>
X-B4-Tracking: v=1; b=H4sIAOJeGWsC/yXMQQ5EQBBA0atIrVVCRyrMVcSCnkIRrdOFSMTdp
 4flW/x/gXIQVvgkFwQ+RGV1EXmagB1bNzDKNxpMZig3WYVhtbMdxaMOirtbWo8VE5mSiKkgiKE
 P3Mv5TOvmte7dxHb7n+C+f/mired2AAAA
X-Change-ID: 20261209-rockchip-sgs-unmap-9e662866e646
To: herbert@gondor.apana.org.au, clabbe@baylibre.com, heiko@sntech.de, 
 davem@davemloft.net
Cc: linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-crypto@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 john@keeping.me.uk
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796824803; l=1742;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=fHfuSn/cjBU89HXu88FD5dRnRgCMF/hS/ZlNeWE0pMY=;
 b=p3E8hD5p3QFVNwUCakSDikUkCH/QQTAdKZWZ4nRd99MpMcIOOLZeILTnrl8K+yfw6e5IkMGkH
 rTESc0skrWKACAjSbfdV9M+MRls4G3SJEJ5P6eEgMsGFGvCWKhQ53R1
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

When the source and destination scatterlists differ, rk_cipher_run()
maps the source first and then the destination:

	err = dma_map_sg(rkc->dev, sgs, 1, DMA_TO_DEVICE);
	...
	err = dma_map_sg(rkc->dev, sgd, 1, DMA_FROM_DEVICE);
	if (err <= 0) {
		err = -EINVAL;
		goto theend_sgs;
	}

This is the only jump to theend_sgs. But theend_sgs unmaps both the
source and the destination, so it calls dma_unmap_sg() on the
destination entry that was never mapped.

Only unmap the source there.

Found with a static analysis tool and checked by hand.

Fixes: 57d67c6e8219 ("crypto: rockchip - rework by using crypto_engine")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm64 (W=1, no new warnings); I don't have an RK3288
or RK3399 board.
---
 drivers/crypto/rockchip/rk3288_crypto_skcipher.c | 7 +------
 1 file changed, 1 insertion(+), 6 deletions(-)

diff --git a/drivers/crypto/rockchip/rk3288_crypto_skcipher.c b/drivers/crypto/rockchip/rk3288_crypto_skcipher.c
index 3f285175a194..b46a7a23fccd 100644
--- a/drivers/crypto/rockchip/rk3288_crypto_skcipher.c
+++ b/drivers/crypto/rockchip/rk3288_crypto_skcipher.c
@@ -420,12 +420,7 @@ static int rk_cipher_run(struct crypto_engine *engine, void *async_req)
 	return 0;
 
 theend_sgs:
-	if (sgs == sgd) {
-		dma_unmap_sg(rkc->dev, sgs, 1, DMA_BIDIRECTIONAL);
-	} else {
-		dma_unmap_sg(rkc->dev, sgs, 1, DMA_TO_DEVICE);
-		dma_unmap_sg(rkc->dev, sgd, 1, DMA_FROM_DEVICE);
-	}
+	dma_unmap_sg(rkc->dev, sgs, 1, DMA_TO_DEVICE);
 theend_iv:
 	pm_runtime_put_autosuspend(rkc->dev);
 	return err;



