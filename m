From: Hugo Sales <hugo@hsal.es>
Date: Sun, 13 Dec 2026 20:45:37 +0000
Subject: [PATCH 3/9] drm/sysfs: Use drm_connector_for_each_mode() in
 modes_show()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-drm-connector-modes-lockdep-v1-3-3d30b2915dfa@hsal.es>
References: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
In-Reply-To: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Joonas Lahtinen <joonas.lahtinen@linux.intel.com>, 
 Tvrtko Ursulin <tursulin@ursulin.net>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 intel-gfx@lists.freedesktop.org, intel-xe@lists.freedesktop.org, 
 =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Inki Dae <inki.dae@samsung.com>, Seung-Woo Kim <sw0312.kim@samsung.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Laurent Pinchart <laurent.pinchart@ideasonboard.com>, 
 Geert Uytterhoeven <geert+renesas@glider.be>, 
 Yannick Fertre <yannick.fertre@foss.st.com>, 
 Raphael Gallais-Pou <raphael.gallais-pou@foss.st.com>, 
 Philippe Cornu <philippe.cornu@foss.st.com>, 
 Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Alex Deucher <alexander.deucher@amd.com>, amd-gfx@lists.freedesktop.org, 
 Hugo Sales <hugo@hsal.es>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=801; i=hugo@hsal.es;
 h=from:subject:message-id; bh=pGmosldRbM8qHJx4Qn2njbKm5tVO0WKvYmy/q5p66Wc=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ319YU752y54H0zedmTUh7Uvq88Q/L9Uuxd4Ke
 rM3st6jrFu8o5SFQYyLQVZMkUX3hicDy8TJM3OKni+BmcPKBDKEgYtTACZyOobhn5Hrpf3zu66H
 T+gN59k6Y+KcNaaHPrf/mtUV+OXbh0XmSqcZGXY3PxBw3lUrU7/DxfdNbsn5Re+V38f17VpwbdH
 Dw4tEPvMDALF5Urk=
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

modes_show() holds mode_config.mutex. Walk connector->modes with
drm_connector_for_each_mode() so the loop asserts it

Signed-off-by: Hugo Sales <hugo@hsal.es>
---
 drivers/gpu/drm/drm_sysfs.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/drm_sysfs.c b/drivers/gpu/drm/drm_sysfs.c
index 7b16d32b6ff6..8b962b32fd82 100644
--- a/drivers/gpu/drm/drm_sysfs.c
+++ b/drivers/gpu/drm/drm_sysfs.c
@@ -285,7 +285,7 @@ static ssize_t modes_show(struct device *device,
 	int written = 0;
 
 	mutex_lock(&connector->dev->mode_config.mutex);
-	list_for_each_entry(mode, &connector->modes, head) {
+	drm_connector_for_each_mode(mode, connector) {
 		written += scnprintf(buf + written, PAGE_SIZE - written, "%s\n",
 				    mode->name);
 	}

-- 
2.56.0

