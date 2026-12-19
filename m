From: John Earle <John.Earle@Blackchamber.io>
Date: Sat, 19 Dec 2026 07:15:56 -0500
Subject: [PATCH bpf-next v2] libbpf: Reject non-split BTF and split base
 BTF in btf__relocate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-btf-relocate-split-base-v2-1-f430192729df@Blackchamber.io>
X-B4-Tracking: v=1; b=H4sIAHt1JmsC/4WPyw6CMBBFf4XM2lHa8HRl/A3Doi2DVKGQthIM4
 d+lGNcu78yZkzsLOLKaHJyjBSxN2unBbIEfIlCtMHdCXW8ZeMwzxlmK0jdoqRuU8IRu7LRHKRx
 hUTQ8z8siTUoJ2/VoqdHzbr6BHBs0NHuovhv3kg9SPogDuwukFUa1YfSjT71wnmwgWu38YN97z
 Yntzr+NJoYxpnWecJGwTMX8cu2Eem5v9ZLsUQ9Qrev6AYvkW9ECAQAA
X-Change-ID: 20261215-btf-relocate-split-base-88f27798549b
To: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>
Cc: Alan Maguire <alan.maguire@oracle.com>, bpf@vger.kernel.org, 
 John Earle <John.Earle@Blackchamber.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797682555; l=1998;
 i=John.Earle@Blackchamber.io; s=20261216; h=from:subject:message-id;
 bh=LObZkE0PmYdZZg1FzGewkWBpvKZaV6JFedeisjeR1ss=;
 b=QXTQo0Ol3cwTsJm7TAKTmuXP2JXF6ctM9WzrOPO5wHQIQs9hEKU8Kil+gNieA8HfogWxbHNih
 wZPfCe/pOBgBeOQ+bpje8NUH+0BFcTXWMtaQ+FGCHiHS3qIFYFc2QCC
X-Developer-Key: i=John.Earle@Blackchamber.io; a=ed25519;
 pk=8/3O4pRk65ivk41y2BSa1u9/x8MvMcsIZaktS2alN9c=
X-Endpoint-Received: by B4 Relay for John.Earle@Blackchamber.io/20261216 with auth_id=1894
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btf_relocate() assumes that btf is split BTF and that neither its
distilled base nor the new base is itself split BTF, but checks none of
this:

- For non-split BTF, btf__base_btf(btf) is NULL and btf__type_cnt()
  dereferences it.
- For split base BTF, name offsets run past the base's own string
  section, so base_name_cnt[] and str_map[], which are sized by that
  section, are indexed out of bounds.

Return -EINVAL in these cases. kbuild distills module BTF only against
vmlinux BTF, so the kernel is not affected.

Fixes: 19e00c897d50 ("libbpf: Split BTF relocation")
Suggested-by: Alexei Starovoitov <ast@kernel.org>
Signed-off-by: John Earle <John.Earle@Blackchamber.io>
---
Changes in v2:
- Fold patches 1 and 2, and also reject a split distilled base (Alexei)
- Drop the comment and the selftest patch (Alexei)
- Retarget to bpf-next
- Link to v1: https://patch.msgid.link/20261215-btf-relocate-split-base-v1-0-5d742a416c02@Blackchamber.io
---
 tools/lib/bpf/btf_relocate.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/tools/lib/bpf/btf_relocate.c b/tools/lib/bpf/btf_relocate.c
index e55dd75f6..5ccff929d 100644
--- a/tools/lib/bpf/btf_relocate.c
+++ b/tools/lib/bpf/btf_relocate.c
@@ -452,8 +452,12 @@ int btf_relocate(struct btf *btf, const struct btf *base_btf, __u32 **id_map,
 	__u32 id, i;
 
 	r.dist_base_btf = btf__base_btf(btf);
-	if (!base_btf || r.dist_base_btf == base_btf)
+	if (!base_btf || !r.dist_base_btf || r.dist_base_btf == base_btf)
 		return -EINVAL;
+	if (btf__base_btf(base_btf) || btf__base_btf(r.dist_base_btf)) {
+		pr_warn("base BTF for relocation must not be split BTF\n");
+		return -EINVAL;
+	}
 
 	r.nr_dist_base_types = btf__type_cnt(r.dist_base_btf);
 	r.nr_base_types = btf__type_cnt(base_btf);

---
base-commit: a51416fc1eb0794444310c4573740dd2cae3a7cb
change-id: 20261215-btf-relocate-split-base-88f27798549b

Best regards,
--  
John Earle <John.Earle@Blackchamber.io>

