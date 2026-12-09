From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Date: Wed, 09 Dec 2026 10:33:37 +0700
Subject: [PATCH bpf-next v2] bpftool: Skip cgroups removed during cgroup
 tree walk
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-bpftool-cgroup-tree-enoent-v2-1-db44ef6becfb@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQqDMBBFr1Jm3SlNtIJd9R7FhUkmOqAZSVKxi
 Hdv8AT9u8/jv79DosiU4HnZIdLKiSWUoq8XsGMfBkJ2pYO+60aVoFl8FpnQDlE+C+ZIhBSEQkb
 VaGcetW37lqAIlkiet1P+hrLDQFuGrpCRU5b4PV9XdfJ/DlaFCn1lvHXO1L5yr2HuebpZmaE7j
 uMHoLmMac4AAAA=
X-Change-ID: 20261111-bpftool-cgroup-tree-enoent-162db54c9a9e
To: Quentin Monnet <qmo@kernel.org>, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Roman Gushchin <roman.gushchin@linux.dev>, Jakub Kicinski <kuba@kernel.org>
Cc: bpf@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796787254; l=2433;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=6SFanYaiYerY9mbJRJHjeEOK11pniHgmbDMwEq7Lqh4=;
 b=4G/LX83ufT7LOcAXIll2xAn6Ji7Q2FNeVaiuWLikIz8fQWyO69rQ+cuQQ90+ndu/jNabJzN+c
 ttWrQWPGjJQDJkw2Ok+3v+tENi1U8IG2YwFrLSpVPPz3wWYllH55KhX
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a cgroup is removed after being found by nftw(), open() or
cgroup_has_attached_progs() in do_show_tree_fn() returns ENOENT.
This is treated as a fatal error so the walk stops and the rest of
the tree isn't listed. This is common on systemd hosts as
transient scopes are created and removed all the time.

With "systemd-run --user --scope true" running in a loop, the walk
fails within a few hundred runs:

  Error: can't query bpf programs attached to /sys/fs/cgroup/user.slice/user-1000.slice/user@1000.service/app.slice/run-p126141-i75408.scope: No such file or directory

Treat ENOENT as the cgroup being gone and continue the walk. With
this patch, 2000 runs in a row complete without error.

Link: https://github.com/libbpf/bpftool/issues/159
Fixes: 2058b38371d0 ("bpftool: introduce cgroup tree command")
Acked-by: Quentin Monnet <qmo@kernel.org>
Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
The ENODEV originally reported in #159 was fixed by 98b303c9bf05
("bpftool: Query only cgroup-related attach types"). This fixes the
ENOENT race that still breaks cgroup tree on bpftool v7.6.0.
---
Changes in v2:
- Rebase on bpf-next, add Quentin's Acked-by, no code changes
- Link to v1: https://lore.kernel.org/r/20261111-bpftool-cgroup-tree-enoent-v1-1-f3bfcddb4f3d@gmail.com
---
 tools/bpf/bpftool/cgroup.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/tools/bpf/bpftool/cgroup.c b/tools/bpf/bpftool/cgroup.c
index fee1a260f6d1..be1c9d5a3bd4 100644
--- a/tools/bpf/bpftool/cgroup.c
+++ b/tools/bpf/bpftool/cgroup.c
@@ -463,12 +463,19 @@ static int do_show_tree_fn(const char *fpath, const struct stat *sb,
 
 	cgroup_fd = open(fpath, O_RDONLY);
 	if (cgroup_fd < 0) {
+		/* cgroup may have been removed after nftw() found it */
+		if (errno == ENOENT)
+			return 0;
 		p_err("can't open cgroup %s: %s", fpath, strerror(errno));
 		return SHOW_TREE_FN_ERR;
 	}
 
 	has_attached_progs = cgroup_has_attached_progs(cgroup_fd);
 	if (has_attached_progs < 0) {
+		if (errno == ENOENT) {
+			close(cgroup_fd);
+			return 0;
+		}
 		p_err("can't query bpf programs attached to %s: %s",
 		      fpath, strerror(errno));
 		close(cgroup_fd);

---
base-commit: a1cee05b9e57ac871fbc20ff7dfc093b22b9923f
change-id: 20261111-bpftool-cgroup-tree-enoent-162db54c9a9e

Best regards,
-- 
Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>

