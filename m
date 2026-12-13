From: Hugo Sales <hugo@hsal.es>
Subject: [PATCH 0/9] drm: Assert mode_config.mutex when walking
 connector->modes
Date: Sun, 13 Dec 2026 20:45:34 +0000
Message-Id: <20261213-drm-connector-modes-lockdep-v1-0-3d30b2915dfa@hsal.es>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm3CEB3QqxgX2KlalSlp1ZgQ7
 s6gy7f4fwJnE3Y4VBMYf8RFc0HYVEC3Pl8ZJRVDUzcxhHqLyQYkzZnppYaDJnZ8Kj0Sj0gd7WP
 f7qjtIpTDaHyR7+9+PP3t7/O9pOsS5nkBdoxVmX8AAAA=
X-Change-ID: 20261104-drm-connector-modes-lockdep-c8c96a75c786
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=3100; i=hugo@hsal.es;
 h=from:subject:message-id; bh=I6kpu/iKW7AhUHeD4gdeZuk2JRA1lpjU5k9dtx9wUwc=;
 b=owJ4nJvAy8zAJVbLU7f+5A3TBYyn1ZIYsuWZ3/+IzHgiPqs7/M+KYzIB9k8LV5XOeHq97u/qf
 8m1K8/Wiq3rKGVhEONikBVTZNG94cnAMnHyzJyi50tg5rAygQxh4OIUgImssWFk2G3wVCa9+3B8
 WmL/2RP/uTKLk78K/vC+cW+2f2Jkg5DZV0aGSccm3E7coP9uS8bj+rIzvvqy5V9LE9i4Y1KO5H2
 47/iIFQCRYE13
X-Developer-Key: i=hugo@hsal.es; a=openpgp;
 fpr=193D095149CF7E8737B39064D912B0DB205A91C1
X-Endpoint-Received: by B4 Relay for hugo@hsal.es/default with auth_id=1417
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mode_config.mutex protects connector->modes, but nothing checks that
readers hold it. amdgpu_dm walked the list from atomic_check without the
lock, and nothing warned. Ville suggested lockdep asserts where
connector->modes is read, through list iterators that include the assert:
https://lore.kernel.org/r/auh8pUx_kXUYSdZ8@intel.com

Patch 1 adds drm_connector_for_each_mode(), which asserts the lock the
way drm_client_for_each_modeset() does, and
drm_connector_assert_modes_held() for list_empty() and list_first_entry()
users. Patches 2 to 5 and 7 convert the core and helper readers, which
already hold the lock. Patch 6 makes the drm_client_modeset tests take
the lock, so the assert patch 7 adds doesn't fire in them. Patch 8
converts i915's debugfs, and patch 9 the HDMI state helper tests, which
already take the lock

Readers that run under the modeset locks without mode_config.mutex, and
can't take it there, are left alone. Each one needs its own fix:

- exynos: hdmi_mode_fixup()
- shmobile: shmob_drm_encoder_mode_fixup()
- stm/lvds: lvds_connector_atomic_check(), lvds_config_mode() from
  atomic_enable, and lvds_pixel_clk_determine_rate()
- amdgpu_dm: create_stream_for_sink() and
  amdgpu_dm_get_highest_refresh_rate_mode() from atomic_check. My amdgpu
  series [1] copies the two modes they need at probe time

None of them use the new iterator, so they don't warn yet, and this
series doesn't depend on [1]. I'll convert the amdgpu_dm readers that
do hold the lock once [1] lands

[1] https://lore.kernel.org/r/20261114-amdgpu-modes-four-v1-0-f11e2a6cd407@hsal.es

---
Hugo Sales (9):
      drm/connector: Add drm_connector_for_each_mode()
      drm/connector: Use drm_connector_for_each_mode() in GETCONNECTOR
      drm/sysfs: Use drm_connector_for_each_mode() in modes_show()
      drm/probe-helper: Use drm_connector_for_each_mode()
      drm/modes: Use drm_connector_for_each_mode() in drm_connector_list_update()
      drm/tests: Hold mode_config.mutex for drm_connector_pick_cmdline_mode()
      drm/client: Assert mode_config.mutex when reading connector->modes
      drm/i915/display: Use drm_connector_for_each_mode() in debugfs
      drm/tests: Use drm_connector_for_each_mode() in the HDMI state helper tests

 drivers/gpu/drm/drm_client_modeset.c               | 14 ++++++-----
 drivers/gpu/drm/drm_connector.c                    |  6 ++---
 drivers/gpu/drm/drm_modes.c                        |  2 +-
 drivers/gpu/drm/drm_probe_helper.c                 |  6 ++---
 drivers/gpu/drm/drm_sysfs.c                        |  2 +-
 .../gpu/drm/i915/display/intel_display_debugfs.c   |  2 +-
 drivers/gpu/drm/tests/drm_client_modeset_test.c    |  6 ++---
 drivers/gpu/drm/tests/drm_hdmi_state_helper_test.c |  6 ++---
 include/drm/drm_connector.h                        | 28 +++++++++++++++++++++-
 9 files changed, 49 insertions(+), 23 deletions(-)
---
base-commit: a2ed11ba63f14b369c5d52b524e83a796338218f
change-id: 20261104-drm-connector-modes-lockdep-c8c96a75c786

Best regards,
--  
Hugo Sales <hugo@hsal.es>

