From: Dave Airlie <airlied@redhat.com>
Date: Tue, 15 Dec 2026 16:13:58 +1000
Subject: [PATCH 3/4] drm/nouveau: add a separate lock class for internal
 drm client.
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-nouveau-no-wake-v1-3-f498cc90a688@redhat.com>
References: <20261215-nouveau-no-wake-v1-0-f498cc90a688@redhat.com>
In-Reply-To: <20261215-nouveau-no-wake-v1-0-f498cc90a688@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1549; i=airlied@redhat.com;
 h=from:subject:message-id; bh=UjgdOfbFujiCvXtpqU5AH5YEJ8b3+1UvGtDvg7dLa20=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrINqsyh/AGfH+BRmreFXh0T6Rp3Ve/7Xaek9fX
 ik5IMdVVSOJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayDarAAKCRAMdPNZecSG
 vnAvEAChNBkb6MCXWZUYCVVl3UvtfkfCU3xoSO/C28B3KdtFVqjxjAMnAV81lEEnlbo6JWtMUuv
 Yrgd1OOgTcuCyIOlOi1GOdHQh+0uM2e47TyLmWzWM0SOpM086JSnlCk+AKqp5eP4L7xqzhf+f95
 Waxbmira8rmJwKJXrkJ6i32JqCoi4rWnWULx8WxvYavkNyQpainZWLaW3tdyAJRpS2ZLbSD2Ivp
 Jb5tklKfeEjZqE1VZnw9EZS/3uIVLHPAngV0JGCAC2FQUBq/bT2xGPs2SvhBqSRu5m6pcon8rDl
 0wtrTBczhXcRtGV8yeBXqVYJMvzLIkLqXFx429CDPs3Quwh1TCLp41K6oQrJjjVrC/mS9UBD0GC
 mzmlMszZu0IsjqpZ480Ru51tVjnRwPO05EDLj+kzAGa+p1bk3v7nYW/PZSmIxii5uhTT+T+Tyno
 RZZX+xywBUPhzG6w5r/Q5lLgFPOxdXZWE9xvLcQjgvU6y7fE6dBFgkK4tC9mQ3c9dQpLlu3jvuP
 oeTbxLf3lZHgC1dk/kvAgsKxJha7qtmMBhCxbRSfteoOJqQwi4lMsvSNyEzPReyq9KgP1NhrrQh
 Q76YZ/tDMY6dTPqpq6/f5y/4Tq6P87uc28NtB9YZ9qnL24Vs6OpRYGkPbRwJiJDwG7KUF1RPsCl
 ixo54XFvd/vd4aA==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The internal drm client needs to take locks in an order that
normal userspace clients will never do, this is due to drm client
being responsible for handling the copy engine channel used for
eviction.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nouveau_drm.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/gpu/drm/nouveau/nouveau_drm.c b/drivers/gpu/drm/nouveau/nouveau_drm.c
index 30311688618c..8580964c95cf 100644
--- a/drivers/gpu/drm/nouveau/nouveau_drm.c
+++ b/drivers/gpu/drm/nouveau/nouveau_drm.c
@@ -632,6 +632,8 @@ nouveau_drm_device_fini(struct nouveau_drm *drm)
 	mutex_destroy(&drm->clients_lock);
 }
 
+static struct lock_class_key drm_client_mutex_class;
+
 static int
 nouveau_drm_device_init(struct nouveau_drm *drm)
 {
@@ -646,6 +648,15 @@ nouveau_drm_device_init(struct nouveau_drm *drm)
 	ret = nouveau_cli_init(drm, "DRM", &drm->client);
 	if (ret)
 		goto fail_wq;
+	/*
+	 * The mutex of the built-in "DRM" client serialises pushes on the
+	 * shared accel channel and is acquired from arbitrary contexts,
+	 * e.g. from TTM moves while holding a GEM object's reservation.
+	 * Give it a lockdep class of its own so it isn't conflated with
+	 * the per-file client mutexes initialised by the same call site,
+	 * which are only ever held as the outermost lock of an ioctl.
+	 */
+	lockdep_set_class(&drm->client.mutex, &drm_client_mutex_class);
 
 	INIT_LIST_HEAD(&drm->clients);
 	mutex_init(&drm->clients_lock);

-- 
2.56.1

