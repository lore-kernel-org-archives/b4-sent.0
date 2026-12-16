From: Jim Cromie <jim.cromie@gmail.com>
Subject: [PATCH v2 0/2] drm/print,dyndbg: mark __drm_debug __read_mostly,
 restore to uint
Date: Wed, 16 Dec 2026 12:47:20 -0700
Message-Id: <20261216-drm-print-rd-mostly-v2-0-64906b347d03@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqDQAwF0KuEvzagwSrOVUoX6qRtQEfJiLSId
 xd8B3gHsrppRqADrrtlWxICSUEYv336KFtEIEgpTSVVw9FnXt3Sxh55XvI2/Vn7oa7bRxy6UVA
 QVte3/e71+TrPC3LJFD9lAAAA
X-Change-ID: 20261216-drm-print-rd-mostly-eab4475db9c2
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jason Baron <jbaron@akamai.com>, Andrew Morton <akpm@linux-foundation.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 Jim Cromie <jim.cromie@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797450442; l=1686;
 i=jim.cromie@gmail.com; s=20260203; h=from:subject:message-id;
 bh=cBUgPcxIvq/pLYMk8/saOqgtzUkNqsee73ZlsuQtDdU=;
 b=SqE+zW5UI8499Z7niRRKQTg+NCDqht97D6+Ul1f+eiiS64hdvOq3tFW1H8dmCB1KCkfYPVCef
 LeuGo46gxjgBPWi8L9DinOC/uAZ2VkpJJYwW3eq44pasT3v9KNf8bTG
X-Developer-Key: i=jim.cromie@gmail.com; a=ed25519;
 pk=C6E5ODlPQo7ZBynATXH9wg7K6HxP0pIXyf4s38Qw0XE=
X-Endpoint-Received: by B4 Relay for jim.cromie@gmail.com/20260203 with auth_id=958
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series improves __drm_debug cacheline placement and restores its
type to unsigned int:

1. Mark __drm_debug as __read_mostly to move it out of .bss into
   .data..read_mostly, isolating it from writable .bss globals in
   built-in DRM builds. In a 12-vkcube test, its read rate is ~83.3 kHz.

2. Shrink __drm_debug and struct ddebug_class_param.bits from unsigned
   long back to unsigned int, updating lib/dynamic_debug.c and
   lib/test_dynamic_debug.c callers accordingly.

NOTES:

drm and dyndbg are coupled on __drm_debug's size and type, so changing
the size requires coordination between DRM and dyndbg. The coupling
allows dyndbg to keep state in __drm_debug while letting drm use it in
cases where static-key drm_*dbg() macros do not fit.

Signed-off-by: Jim Cromie <jim.cromie@gmail.com>
---
Changes in v2:
- Reword patch 1 commit message and cover summary to explain drm-y
  alphabetical .bss packing across separate files and CONFIG_DRM=y vs
  CONFIG_DRM=m .data..read_mostly alignment, dropping the claim that
  the neighboring .bss globals are hot writers (per sashiko v1).

---
Jim Cromie (2):
      drm/print: Mark __drm_debug as __read_mostly
      drm/print,dyndbg: restore __drm_debug to uint from ulong

 drivers/gpu/drm/drm_print.c   | 4 ++--
 include/drm/drm_print.h       | 2 +-
 include/linux/dynamic_debug.h | 2 +-
 lib/dynamic_debug.c           | 8 +++++---
 lib/test_dynamic_debug.c      | 2 +-
 5 files changed, 10 insertions(+), 8 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261216-drm-print-rd-mostly-eab4475db9c2

Best regards,
-- 
Jim Cromie <jim.cromie@gmail.com>

