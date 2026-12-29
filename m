From: "David R. Hedges" <linuxdev844@thelittleman.net>
Date: Tue, 29 Dec 2026 14:36:26 -0600
Subject: [PATCH v2 1/6] drm/nouveau: cancel the DP IRQ work when the
 display is shut down
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-nouveau-dp-relink-v2-1-7dd29fe01bb8@thelittleman.net>
References: <20261229-nouveau-dp-relink-v2-0-7dd29fe01bb8@thelittleman.net>
In-Reply-To: <20261229-nouveau-dp-relink-v2-0-7dd29fe01bb8@thelittleman.net>
To: Lyude Paul <lyude@redhat.com>, Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@intel.com>, Ben Skeggs <bskeggs@nvidia.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Fr=C3=A9d=C3=A9ric_Mah=C3=A9?= <frederic.mahe@cirad.fr>, 
 stable@vger.kernel.org, sashiko-bot <sashiko-bot@kernel.org>, 
 "David R. Hedges" <linuxdev844@thelittleman.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798576588; l=1965;
 i=linuxdev844@thelittleman.net; s=20261103; h=from:subject:message-id;
 bh=mqQptOMjJx3yyoaixnTLYCj3bRE2Krtt2OFB3oG4nkA=;
 b=gOxAhkeZ90mOibYwXh/FY3hmSQoDCA3inNmHltUIiGnFeieXHeDveHJUmDNPRWIk9Wqlqphds
 v3F8OgJpbBRCcNpFja8B46bfv8siyqu18u1fI+Q7HZz46LM5BNf0ssS
X-Developer-Key: i=linuxdev844@thelittleman.net; a=ed25519;
 pk=Cynzuei/w0GLdh3LuNJdvH7aaszLrHSxY5UyujS7l+g=
X-Endpoint-Received: by B4 Relay for linuxdev844@thelittleman.net/20261103 with auth_id=1397
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nouveau_display_fini() blocks each connector's IRQ event and, unless
it's runtime suspending, cancels the HPD worker, but leaves alone the
IRQ work that an earlier event may have queued.  nouveau_dp_irq() can
then still run once nouveau_display_fini() has returned.  On system
suspend it goes on talking to the sink over AUX and schedules the HPD
worker again after it has been cancelled.  On driver unload it can run
after drm_mode_config_cleanup() has freed the encoders, which it looks
the DP encoder up among: nouveau_connector_destroy() has cancelled the
work since commit f60849975a88 ("drm/nouveau: cancel the DP IRQ work
before freeing the connector"), but connectors are destroyed after
encoders.

Cancel the IRQ work once its event has been blocked, before the HPD
worker it can schedule is cancelled.  nouveau_dp_irq() doesn't wait for
runtime PM, so this is safe on runtime suspend as well.

Fixes: 773eb04d14a1 ("drm/nouveau/disp: expose conn event class")
Cc: stable@vger.kernel.org
Reported-by: sashiko-bot <sashiko-bot@kernel.org>
Closes: https://lore.kernel.org/r/sashiko-outbox-195994@kernel.org
Signed-off-by: David R. Hedges <linuxdev844@thelittleman.net>
---
 drivers/gpu/drm/nouveau/nouveau_display.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/gpu/drm/nouveau/nouveau_display.c b/drivers/gpu/drm/nouveau/nouveau_display.c
index 38693432a0aa..c1e36a004a8c 100644
--- a/drivers/gpu/drm/nouveau/nouveau_display.c
+++ b/drivers/gpu/drm/nouveau/nouveau_display.c
@@ -598,6 +598,11 @@ nouveau_display_fini(struct drm_device *dev, bool suspend, bool runtime)
 		struct nouveau_connector *conn = nouveau_connector(connector);
 		nvif_event_block(&conn->irq);
 		nvif_event_block(&conn->hpd);
+
+		/* nouveau_dp_irq() can schedule hpd_work, and doesn't wait for
+		 * runtime PM.
+		 */
+		cancel_work_sync(&conn->irq_work);
 	}
 	drm_connector_list_iter_end(&conn_iter);
 

-- 
2.55.0

