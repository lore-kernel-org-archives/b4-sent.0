From: John Earle <John.Earle@Blackchamber.io>
Date: Tue, 15 Dec 2026 19:34:18 -0500
Subject: [PATCH bpf 1/3] libbpf: Reject non-split BTF in btf__relocate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-btf-relocate-split-base-v1-1-5d742a416c02@Blackchamber.io>
References: <20261215-btf-relocate-split-base-v1-0-5d742a416c02@Blackchamber.io>
In-Reply-To: <20261215-btf-relocate-split-base-v1-0-5d742a416c02@Blackchamber.io>
To: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, Shuah Khan <shuah@kernel.org>
Cc: Alan Maguire <alan.maguire@oracle.com>, bpf@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, John Earle <John.Earle@Blackchamber.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797381266; l=1331;
 i=John.Earle@Blackchamber.io; s=20261216; h=from:subject:message-id;
 bh=entMjJZDTXSNm+J4bUHDVOCz+wuXtFPI93hA3hgH/84=;
 b=H5LxxZ2Ek5YktDPI4OmeE6c+Ma8kx+3o4GcEaBRgSqycjtNvjCC5KSElMRgSilHYJWxuA5b+y
 hw+L9VMUOgBD/8gNrmMmBMboGiqPJmlAy3lQfmvBzGEC8OPMhiB7x76
X-Developer-Key: i=John.Earle@Blackchamber.io; a=ed25519;
 pk=8/3O4pRk65ivk41y2BSa1u9/x8MvMcsIZaktS2alN9c=
X-Endpoint-Received: by B4 Relay for John.Earle@Blackchamber.io/20261216 with auth_id=1894
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btf__relocate() is documented to take split BTF, but btf_relocate()
only checks that btf's base differs from base_btf. For non-split BTF,
btf__base_btf(btf) is NULL, which passes that check, and the next line
calls btf__type_cnt(NULL):

  ERROR: AddressSanitizer: SEGV on unknown address 0x000000000068
      #0 btf__type_cnt btf.c:837
      #1 btf_relocate btf_relocate.c:458
      #2 btf__relocate btf.c:6653

Return -EINVAL when btf has no base BTF.

The kernel only calls btf_relocate() for module BTF that has a distilled
base, so it is not affected.

Fixes: 19e00c897d50 ("libbpf: Split BTF relocation")
Signed-off-by: John Earle <John.Earle@Blackchamber.io>
---
 tools/lib/bpf/btf_relocate.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/tools/lib/bpf/btf_relocate.c b/tools/lib/bpf/btf_relocate.c
index e55dd75f6..250760b13 100644
--- a/tools/lib/bpf/btf_relocate.c
+++ b/tools/lib/bpf/btf_relocate.c
@@ -452,7 +452,7 @@ int btf_relocate(struct btf *btf, const struct btf *base_btf, __u32 **id_map,
 	__u32 id, i;
 
 	r.dist_base_btf = btf__base_btf(btf);
-	if (!base_btf || r.dist_base_btf == base_btf)
+	if (!base_btf || !r.dist_base_btf || r.dist_base_btf == base_btf)
 		return -EINVAL;
 
 	r.nr_dist_base_types = btf__type_cnt(r.dist_base_btf);

-- 
Git-157)

