From: Jim Cromie <jim.cromie@gmail.com>
Date: Wed, 16 Dec 2026 12:47:21 -0700
Subject: [PATCH v2 1/2] drm/print: Mark __drm_debug as __read_mostly
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-drm-print-rd-mostly-v2-1-64906b347d03@gmail.com>
References: <20261216-drm-print-rd-mostly-v2-0-64906b347d03@gmail.com>
In-Reply-To: <20261216-drm-print-rd-mostly-v2-0-64906b347d03@gmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jason Baron <jbaron@akamai.com>, Andrew Morton <akpm@linux-foundation.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797450442; l=1854;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=3CJh5H40k2UA4qz7vujQVTX1nL94xb4Jf8Eo2y+W760=;
 b=FHKQHiANpuIUzwKyWvhFKu0TGxQi8RsNctjOhIP8fg98vlteYdDo4LqKR8la5CcA8siEMOFJt
 W/xGs49sfRVC6P0B5UXsSIoSICfoT8iWC/pGbXL3KcX0wYb085cxiMs
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Under a multi-client workload of 12 concurrent vkcubes on AMD iGPU,
__drm_debug is read at ~83.3 kHz across multiple cores.

But __drm_debug is written only when userspace does:
  echo 0xff > /sys/module/drm/parameters/debug

In built-in (CONFIG_DRM=y) builds, drm-y links objects alphabetically in
drivers/gpu/drm/Makefile, and ~15 intervening objects contribute no
.bss globals. As a result, .bss symbols from separate files
(drm_global_mutex in drm_file.c, drm_lease_idr_object in drm_lease.c,
drm_class in drm_sysfs.c, and drm_debugfs_root in drm_debugfs.c) pack
into the same 64-byte cacheline as __drm_debug — which is not obvious
from inspecting drm_print.c alone.

Mark __drm_debug as __read_mostly to relocate it to .data..read_mostly.
In CONFIG_DRM=y builds this places it alongside other read-mostly globals
(such as edid_fixup, dp_aux_i2c_*, and i915_modparams) in
READ_MOSTLY_DATA(), isolating it from writable .bss neighbors and
future-proofing against new writable globals added nearby. (In modular
CONFIG_DRM=m builds, scripts/module.lds.S does not cacheline-align
.data..read_mostly, though it still groups __drm_debug with read-mostly
data.)

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
 drivers/gpu/drm/drm_print.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/drm_print.c b/drivers/gpu/drm/drm_print.c
index 86cef1a37678..50cdeb1b15e2 100644
--- a/drivers/gpu/drm/drm_print.c
+++ b/drivers/gpu/drm/drm_print.c
@@ -40,7 +40,7 @@
  * __drm_debug: Enable debug output.
  * Bitmask of DRM_UT_x. See include/drm/drm_print.h for details.
  */
-unsigned long __drm_debug;
+unsigned long __drm_debug __read_mostly;
 EXPORT_SYMBOL(__drm_debug);
 
 MODULE_PARM_DESC(debug, "Enable debug output, where each bit enables a debug category.\n"

-- 
2.56.1

