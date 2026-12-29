From: "David R. Hedges" <linuxdev844@thelittleman.net>
Date: Tue, 29 Dec 2026 14:20:14 -0600
Subject: [PATCH v2 5/6] drm/nouveau: don't drop HPD events while the HPD
 worker is pending
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-nouveau-dp-fixes-v2-5-bd8c7074ad9e@thelittleman.net>
References: <20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net>
In-Reply-To: <20261229-nouveau-dp-fixes-v2-0-bd8c7074ad9e@thelittleman.net>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Dave Airlie <airlied@redhat.com>, Ben Skeggs <bskeggs@nvidia.com>, 
 Lyude Paul <lyude.paul@maintainer.cc>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, sashiko-bot <sashiko-bot@kernel.org>, 
 "David R. Hedges" <linuxdev844@thelittleman.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798575663; l=1692;
 i=linuxdev844@thelittleman.net; s=20261103; h=from:subject:message-id;
 bh=IbjwM1NEfaXr0l6ak5XMHy+GFWUsUZIpkLMHOILnvgw=;
 b=asV28tNAUHhOykqsjqaYjntyygg4zYI4EBLttnvu4PZoPTFYrXRDPc6F11Sb+4zBcItf87BHB
 7SteQdQtHCeCDzx0SMG5VI6KjFDdBuLXzx769JUpw9m/GlrtPQ2Ch8A
X-Developer-Key: i=linuxdev844@thelittleman.net; a=ed25519;
 pk=Cynzuei/w0GLdh3LuNJdvH7aaszLrHSxY5UyujS7l+g=
X-Endpoint-Received: by B4 Relay for linuxdev844@thelittleman.net/20261103 with auth_id=1397
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nouveau_connector_hpd() only records an event in the connector's
hpd_pending bits if the connector isn't already marked in
drm->hpd_pending:

	if (!(drm->hpd_pending & mask)) {
		nv_connector->hpd_pending |= bits;
		drm->hpd_pending |= mask;
		schedule_work(&drm->hpd_work);
	}

nouveau_display_hpd_work() clears drm->hpd_pending only once
pm_runtime_get_sync() has returned, so every further event for the
connector until then is dropped.  If an unplug follows an IRQ_HPD in
that window, the worker sees the IRQ bit alone, takes the link check
shortcut, and never detects the unplug.

The mask only decides whether the worker still has to be scheduled.
Record the event bits whatever its value.

Fixes: 016dacb60e6d ("drm/nouveau/kms: pass event mask to hpd handler")
Reported-by: sashiko-bot <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/r/sashiko-outbox-195933@kernel.org
Signed-off-by: David R. Hedges <linuxdev844@thelittleman.net>
---
 drivers/gpu/drm/nouveau/nouveau_connector.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nouveau_connector.c b/drivers/gpu/drm/nouveau/nouveau_connector.c
index cc3caf8de64b..78cbe7982bf9 100644
--- a/drivers/gpu/drm/nouveau/nouveau_connector.c
+++ b/drivers/gpu/drm/nouveau/nouveau_connector.c
@@ -1269,8 +1269,8 @@ nouveau_connector_hpd(struct nouveau_connector *nv_connector, u64 bits)
 	unsigned long flags;
 
 	spin_lock_irqsave(&drm->hpd_lock, flags);
+	nv_connector->hpd_pending |= bits;
 	if (!(drm->hpd_pending & mask)) {
-		nv_connector->hpd_pending |= bits;
 		drm->hpd_pending |= mask;
 		schedule_work(&drm->hpd_work);
 	}

-- 
2.55.0

