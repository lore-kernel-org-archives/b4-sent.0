From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Date: Fri, 01 Jan 2027 11:42:47 +0530
Subject: [PATCH] cgroup/dmem: Respect protection if only the root cgroup is
 shared
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-gift-61-0101-113931-v1-1-c70e2a329dc1@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ5EMBCA4VeROe8kHd0QXkX2YHQwDkiLSBrvr
 svxO/x/hCBeJUCdRfByaNBlTqBPBt3YzoOgumTITV4aMoSD9hsWhA+IbGUJmSourTC7r4NUrl5
 6PZ9r83sddp6k2/4ruK4bNl9Jk3cAAAA=
X-Change-ID: 20270101-gift-61-0101-113931-b19b73ebbd4d
To: Maarten Lankhorst <dev@lankhorst.se>, 
 Maxime Ripard <mripard@kernel.org>, Natalie Vock <nat@pixelcluster.dev>, 
 Tejun Heo <tj@kernel.org>, Johannes Weiner <hannes@cmpxchg.org>, 
 =?utf-8?q?Michal_Koutn=C3=BD?= <mkoutny@suse.com>
Cc: cgroups@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Rahul Kumar Rai <learn.rahul.rai@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798783967; l=1742;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=VgAvhbCt+b3tIh6yYz3XoTGk3VSPfkUsbHdz63z6a0U=;
 b=XDsg7+W26UpkJw1uNCw0okynrO5uCesRvz53TASllHAZIYlq649HuEWt04+pX/B/YHttk5kzD
 zyX5hMIcQz7DIMKY8KiVKuyKhSdLoMa55tpwNROArh097SqeFONlHlj
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dmem_cgroup_state_evict_valuable() ignores dmem.min and dmem.low if the
limit pool belongs to the root cgroup. Since commit 3d33e9c726d6 ("drm/ttm:
Use common ancestor of evictor and evictee as limit pool") that is the case
whenever evictor and evictee are in different top-level cgroups.

On Renoir with 512M of VRAM, a cgroup with dmem.min = 384M uses 307M. After
a process in another top-level cgroup allocates 409M, it has left:

  7.0-rc4                     307M
  v7.4                        0M to 59M (3 runs)
  v7.4 with this change       307M (livepatch)

Remove the check. The code below it handles the root cgroup as well.

Found, tested and written with the help of Claude Code.

Fixes: 3d33e9c726d6 ("drm/ttm: Use common ancestor of evictor and evictee as limit pool")
Cc: stable@vger.kernel.org # v7.3+
Signed-off-by: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
---
Parallel evictions can still overwrite each other's emin and elow. I have a
separate fix for that. I can also send the test program.
---
 kernel/cgroup/dmem.c | 3 ---
 1 file changed, 3 deletions(-)

diff --git a/kernel/cgroup/dmem.c b/kernel/cgroup/dmem.c
index d49ed5d4a923..ad143f45da42 100644
--- a/kernel/cgroup/dmem.c
+++ b/kernel/cgroup/dmem.c
@@ -365,9 +365,6 @@ bool dmem_cgroup_state_evict_valuable(struct dmem_cgroup_pool_state *limit_pool,
 		return true;
 
 	if (limit_pool) {
-		if (!parent_dmemcs(limit_pool->cs))
-			return true;
-
 		for (pool = test_pool; pool && limit_pool != pool; pool = pool_parent(pool))
 			{}
 

---
base-commit: 956b03b2ecdd6305e204079df5d78236c049da40
change-id: 20270101-gift-61-0101-113931-b19b73ebbd4d

Best regards,
--  
Rahul Kumar Rai <learn.rahul.rai@gmail.com>

