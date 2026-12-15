From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Tue, 15 Dec 2026 11:21:07 +0700
Subject: [PATCH] drm/i915/userptr: Fix sg table size for objects of 4 GiB
 or more
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-kbug-l3171-v1-1-b76978276693@gmail.com>
X-B4-Tracking: v=1; b=H4sIADLAIGsC/yXMQQ5AMBBA0avIrDUxlWq4ilhUDQZBWkQi7q5Yv
 sX/F3hyTB6K6AJHB3te5gCMI7C9mTsS3ASDTGSGEpUY670TU4oaRZYr1NJYrYyBEKyOWj6/WVn
 99ns9kN3eA9z3A6mZlXFuAAAA
X-Change-ID: 20261215-kbug-l3171-695172ac75aa
To: Jani Nikula <jani.nikula@linux.intel.com>, 
 Joonas Lahtinen <joonas.lahtinen@linux.intel.com>, 
 Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Tvrtko Ursulin <tursulin@ursulin.net>
Cc: David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Andrzej Hajda <andrzej.hajda@intel.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Nirmoy Das <nirmoy.das@intel.com>, intel-gfx@lists.freedesktop.org, 
 dri-devel@lists.freedesktop.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797308466; l=1975;
 i=anhnh.4work@gmail.com; s=20261210; h=from:subject:message-id;
 bh=PBUfCn3X/xIsjJDszctUb0wOEA/CFF1ju8cpH8SSjYg=;
 b=H4rXgJ9YNSSgf4Gh/1P34Hs4xPeIqD5dbVm/43UPwDCH1oCGgtaZ2fp9BMjDu5KOGNsfTqmmK
 CdPq69W4mFZApa/jWFcUvfESSK5Y0sQ0K6NMVONRgdzxXTBB5Hzo2dB
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=qep3A1lIz9kbrRbJzMKJBUqwrN9O7QoQUSno6aVko3g=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261210 with auth_id=1820
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

i915_gem_userptr_get_pages() computes the sg table size as
num_pages << PAGE_SHIFT in 32 bits, which wraps for userptr objects of
4 GiB or more. The sg table then covers less than the object: the GPU
mapping is wrong, and page lookups near the end of the object walk past
the end of the table. Widen num_pages before the shift.

Tested under KASAN on the i915 mock device in a KVM guest with userptr
objects from 2 GiB to 8 GiB: at 4 GiB and above the unpatched kernel
hits a slab-out-of-bounds read on the last page, while the patched
kernel matches every page and passes i915.mock_selftests=-1. Built
cleanly on x86_64 and i386 with GCC and Clang (W=1).

Found by a static analysis tool.

Fixes: c3bfba9a2225 ("drm/i915: Check for integer truncation on scatterlist creation")
Cc: stable@vger.kernel.org
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/gpu/drm/i915/gem/i915_gem_userptr.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/gpu/drm/i915/gem/i915_gem_userptr.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/i915/gem/i915_gem_userptr.c b/drivers/gpu/drm/i915/gem/i915_gem_userptr.c
index 043095f93ac6..fa709b1030e0 100644
--- a/drivers/gpu/drm/i915/gem/i915_gem_userptr.c
+++ b/drivers/gpu/drm/i915/gem/i915_gem_userptr.c
@@ -123,7 +123,7 @@ static int i915_gem_userptr_get_pages(struct drm_i915_gem_object *obj)
 
 alloc_table:
 	ret = sg_alloc_table_from_pages_segment(st, pvec, num_pages, 0,
-						num_pages << PAGE_SHIFT,
+						(unsigned long)num_pages << PAGE_SHIFT,
 						max_segment, GFP_KERNEL);
 	if (ret)
 		goto err;

---
base-commit: 508ef3a1c389c1e24eb9a96d673bc09297527d2c
change-id: 20261215-kbug-l3171-695172ac75aa

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

