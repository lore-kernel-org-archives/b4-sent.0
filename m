From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 09 Dec 2026 06:36:28 +0000
Subject: [PATCH RFC 2/2] accel/amdxdna: Don't report another process's BO
 usage without CAP_PERFMON
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-amdxdna-query-perm-v1-2-1eef72bd1564@gmail.com>
References: <20261209-amdxdna-query-perm-v1-0-1eef72bd1564@gmail.com>
In-Reply-To: <20261209-amdxdna-query-perm-v1-0-1eef72bd1564@gmail.com>
To: ogabbay@kernel.org, lizhi.hou@amd.com, mamin506@gmail.com
Cc: superm1@kernel.org, linux-kernel@vger.kernel.org, max.zhen@amd.com, 
 dri-devel@lists.freedesktop.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796798186; l=3364;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=JUFy+Eapq1pPjCsyAa6BsFGLT2heq2vH7U/SQWns2WM=;
 b=UVjg4EMf+fu83f3i5R0hNoyCuC/3PUTymSmrD8WbTfOXtcbKrg1EfkTK/6xusI7Zm5tY5++GD
 SMdIuYxuBhsA6twWs8kh5LcX7Vs0Qt0zqJNXr+dWKywOv915QJcHGwZ
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

DRM_AMDXDNA_BO_USAGE takes a PID from the caller and returns the BO
memory used by that process:

	list_for_each_entry(tmp_client, &xdna->client_list, node) {
		if (tmp.pid != tmp_client->pid)
			continue;
		...
		tmp.total_usage += tmp_client->total_bo_usage;

There is no check that the PID is the caller's own, so any user who can
open the accel node can read the NPU memory use of any other process,
including processes of other users.

Return -EPERM for a PID other than the caller's unless the caller has
CAP_PERFMON or CAP_SYS_ADMIN, and update the uAPI comment. For an
unprivileged caller, only count the clients whose file was last used by
the caller, as the previous patch does, rather than matching the PID
number that was recorded when each file was opened.

Found with a static analysis tool and checked by hand.

Fixes: 1f513a3ec3a9 ("accel/amdxdna: Add per-process BO memory usage query support")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Found by code inspection; compile tested only (W=1, sparse), not tested
on hardware.
---
 drivers/accel/amdxdna/amdxdna_gem.c | 9 ++++++++-
 include/uapi/drm/amdxdna_accel.h    | 4 +++-
 2 files changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/accel/amdxdna/amdxdna_gem.c b/drivers/accel/amdxdna/amdxdna_gem.c
index 3de8e1b55aea..1bb671e21362 100644
--- a/drivers/accel/amdxdna/amdxdna_gem.c
+++ b/drivers/accel/amdxdna/amdxdna_gem.c
@@ -10,6 +10,7 @@
 #include <drm/drm_gem_shmem_helper.h>
 #include <drm/drm_print.h>
 #include <drm/gpu_scheduler.h>
+#include <linux/capability.h>
 #include <linux/dma-buf.h>
 #include <linux/dma-direct.h>
 #include <linux/dma-resv.h>
@@ -1602,6 +1603,7 @@ int amdxdna_drm_get_bo_usage(struct drm_device *dev, struct amdxdna_drm_get_arra
 	size_t min_sz = min(args->element_size, sizeof(struct amdxdna_drm_bo_usage));
 	char __user *buf = u64_to_user_ptr(args->buffer);
 	struct amdxdna_dev *xdna = to_xdna_dev(dev);
+	bool all = perfmon_capable();
 	struct amdxdna_client *tmp_client;
 	struct amdxdna_drm_bo_usage tmp;
 
@@ -1616,12 +1618,17 @@ int amdxdna_drm_get_bo_usage(struct drm_device *dev, struct amdxdna_drm_get_arra
 	if (!tmp.pid)
 		return -EINVAL;
 
+	/* Other processes need CAP_PERFMON */
+	if (!all && tmp.pid != task_tgid_nr(current))
+		return -EPERM;
+
 	tmp.total_usage = 0;
 	tmp.internal_usage = 0;
 	tmp.heap_usage = 0;
 
 	list_for_each_entry(tmp_client, &xdna->client_list, node) {
-		if (tmp.pid != tmp_client->pid)
+		if (all ? tmp.pid != tmp_client->pid :
+			  !amdxdna_client_is_current(tmp_client))
 			continue;
 
 		mutex_lock(&tmp_client->mm_lock);
diff --git a/include/uapi/drm/amdxdna_accel.h b/include/uapi/drm/amdxdna_accel.h
index 9e0b44e65004..bfca829e0f7b 100644
--- a/include/uapi/drm/amdxdna_accel.h
+++ b/include/uapi/drm/amdxdna_accel.h
@@ -711,7 +711,9 @@ struct amdxdna_drm_get_array {
 	 * Returns last async error.
 	 *
 	 * %DRM_AMDXDNA_BO_USAGE:
-	 * Returns usage of heap/internal/external BOs.
+	 * Returns usage of heap/internal/external BOs. Querying a process
+	 * other than the caller needs CAP_PERFMON or CAP_SYS_ADMIN, otherwise
+	 * -EPERM is returned.
 	 */
 	__u32 param;
 	/**

-- 
2.34.1

