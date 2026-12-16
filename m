From: John Earle <John.Earle@Blackchamber.io>
Date: Tue, 15 Dec 2026 19:34:19 -0500
Subject: [PATCH bpf 2/3] libbpf: Reject split base BTF in btf__relocate()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-btf-relocate-split-base-v1-2-5d742a416c02@Blackchamber.io>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797381266; l=2795;
 i=John.Earle@Blackchamber.io; s=20261216; h=from:subject:message-id;
 bh=3gf33oC1nxAEZoRUNKqK5PxZONHe13t94j0shyjnWBE=;
 b=zxyvjc+TB8o2/ybzeZASDQ/qP8Hkf8ud/mVk59KBC3Yvtd5BEzoidDMiUaXwy9MOsGUynwIlG
 RKgt9ghHAlbAhPe3PQ4FbxUPZHr8y7PDMIww0ckVRWEKuUA4WmoNnMW
X-Developer-Key: i=John.Earle@Blackchamber.io; a=ed25519;
 pk=8/3O4pRk65ivk41y2BSa1u9/x8MvMcsIZaktS2alN9c=
X-Endpoint-Received: by B4 Relay for John.Earle@Blackchamber.io/20261216 with auth_id=1894
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

btf_relocate() assumes that base_btf's string section starts at offset
0. It sizes base_name_cnt[] by base_btf's own string length and indexes
it with base type name offsets, and it shifts split BTF string offsets
by that same length.

When base_btf is itself split BTF, its name offsets range over
[0, start_str_off + str_len), so base_name_cnt[] is read and
incremented out of bounds, and the rewritten string offsets ignore
start_str_off.

bpftool reaches this through its documented multi-split base option,
with the running kernel's own BTF. Here br_netfilter_distilled.o holds
br_netfilter's BTF from /sys/kernel/btf, distilled with
btf__distill_base():

  $ bpftool -B /sys/kernel/btf/vmlinux -B /sys/kernel/btf/bridge \
        btf dump file br_netfilter_distilled.o
  Segmentation fault

  ERROR: AddressSanitizer: heap-buffer-overflow
  READ of size 1 ... is located 244 bytes to the right of 28951-byte region
      #0 btf_relocate_map_distilled_base btf_relocate.c:234
      #1 btf_relocate btf_relocate.c:490
      #2 btf__relocate btf.c:6653
      #3 btf_parse_elf btf.c:1559
  allocated by: btf_relocate_map_distilled_base btf_relocate.c:225

It crashes with each module BTF used as the second base (bridge, btrfs,
drm, ib_core, dummy). With base_name_cnt[] made large enough, the same
command completes, but the relocated types get wrong names ('',
'ue_offset', 'set' instead of 'br_nf_dev_queue_xmit', ...). Relocation
against split base BTF has therefore never worked, so reject it with
-EINVAL and a warning.

The kernel only relocates module BTF against vmlinux BTF, which is not
split, so it is not affected.

Fixes: 19e00c897d50 ("libbpf: Split BTF relocation")
Signed-off-by: John Earle <John.Earle@Blackchamber.io>
---
 tools/lib/bpf/btf_relocate.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/tools/lib/bpf/btf_relocate.c b/tools/lib/bpf/btf_relocate.c
index 250760b13..b83fb467a 100644
--- a/tools/lib/bpf/btf_relocate.c
+++ b/tools/lib/bpf/btf_relocate.c
@@ -454,6 +454,15 @@ int btf_relocate(struct btf *btf, const struct btf *base_btf, __u32 **id_map,
 	r.dist_base_btf = btf__base_btf(btf);
 	if (!base_btf || !r.dist_base_btf || r.dist_base_btf == base_btf)
 		return -EINVAL;
+	/* Base name offsets index base_name_cnt[], which is sized by base BTF's
+	 * own string section, and split BTF string offsets are shifted by that
+	 * same length. Both assume base BTF's strings start at offset 0, which
+	 * does not hold for split base BTF.
+	 */
+	if (btf__base_btf(base_btf)) {
+		pr_warn("base BTF for relocation must not be split BTF\n");
+		return -EINVAL;
+	}
 
 	r.nr_dist_base_types = btf__type_cnt(r.dist_base_btf);
 	r.nr_base_types = btf__type_cnt(base_btf);

-- 
Git-157)

