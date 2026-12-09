From: =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
Date: Wed, 09 Dec 2026 09:24:02 -0300
Subject: [PATCH bpf-next v3 2/3] libbpf: Load objects with weak typed ksyms
 on kernels without BTF
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261209-libbpf-weak-typed-ksyms-no-vmlinux-btf-v3-2-a2edc9dd0560@condado.dev>
References: <20261209-libbpf-weak-typed-ksyms-no-vmlinux-btf-v3-0-a2edc9dd0560@condado.dev>
In-Reply-To: <20261209-libbpf-weak-typed-ksyms-no-vmlinux-btf-v3-0-a2edc9dd0560@condado.dev>
To: bpf@vger.kernel.org
Cc: Andrii Nakryiko <andrii@kernel.org>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Alexei Starovoitov <ast@kernel.org>, Daniel Borkmann <daniel@iogearbox.net>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, 
 Martin KaFai Lau <martin.lau@linux.dev>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 Emil Tsalapatis <emil@etsalapatis.com>, Samuel Wu <wusamuel@google.com>, 
 Shuah Khan <shuah@kernel.org>, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, tweek@google.com, 
 =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796819042; l=2992;
 i=gg@condado.dev; s=20261205; h=from:subject:message-id;
 bh=woiLb9DeU2qylAos41qCbUrn/MQxMAja+hwDamlvB6Y=;
 b=49FblHHAcJrHST9geeHINX6n6cxEOew/FXOEpaH/sJBMHQCvp/6NwcOcyG+jbyjw/ryaPAA36
 qHvRDhBFr7uD96KgW/PBTwG1v1n15IaT3fkUSxsm1cNs0a5oFcrUZHh
X-Developer-Key: i=gg@condado.dev; a=ed25519;
 pk=iqdtnNU73f31AFToNb/1HhaWgNZlFWKaIzcm7iTVwI4=
X-Endpoint-Received: by B4 Relay for gg@condado.dev/20261205 with auth_id=1757
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An object that declares a typed ksym makes libbpf load vmlinux BTF, and
bpf_object__load() fails when the kernel was built without
CONFIG_DEBUG_INFO_BTF:

  libbpf: failed to find valid kernel BTF
  libbpf: Error loading vmlinux BTF: -ESRCH

It fails even when every typed ksym is weak and btf_custom_path serves
the CO-RE relocations. Weak ksyms are optional: when one is missing
from kernel BTF, libbpf leaves it unresolved, its address is 0, and a
call to an unresolved kfunc is poisoned and must be dead code. A kernel
without BTF has no kfunc and no typed variable to resolve to, so it is
the same case.

Stop counting typed ksyms in obj_needs_vmlinux_btf(). Have
bpf_object__resolve_externs() load vmlinux BTF before it resolves the
typed ksyms, and leave them unresolved when there is none (-ESRCH). Its
last loop already rejects an unresolved strong ksym, so an object with
one fails as before. Any other error loading kernel BTF stays fatal and
reaches bpf_object__load() unchanged.

-ESRCH is also what a process gets when the kernel has BTF but it
cannot see /sys/kernel/btf, in a container without sysfs for example.
Its weak kfuncs then read as absent although the kernel has them, so
the "Error loading vmlinux BTF" warning stays.

Suggested-by: Alexei Starovoitov <ast@kernel.org>
Signed-off-by: Geyslan Gregório <gg@condado.dev>
---
 tools/lib/bpf/libbpf.c | 20 ++++++++------------
 1 file changed, 8 insertions(+), 12 deletions(-)

diff --git a/tools/lib/bpf/libbpf.c b/tools/lib/bpf/libbpf.c
index e3e17bbfa960..b74573bca034 100644
--- a/tools/lib/bpf/libbpf.c
+++ b/tools/lib/bpf/libbpf.c
@@ -3740,7 +3740,6 @@ static bool obj_needs_vmlinux_btf(const struct bpf_object *obj)
 {
 	struct bpf_program *prog;
 	struct bpf_map *map;
-	int i;
 
 	/* CO-RE relocations need kernel BTF, only when btf_custom_path
 	 * is not specified
@@ -3748,15 +3747,6 @@ static bool obj_needs_vmlinux_btf(const struct bpf_object *obj)
 	if (obj->btf_ext && obj->btf_ext->core_relo_info.len && !obj->btf_custom_path)
 		return true;
 
-	/* Support for typed ksyms needs kernel BTF */
-	for (i = 0; i < obj->nr_extern; i++) {
-		const struct extern_desc *ext;
-
-		ext = &obj->externs[i];
-		if (ext->type == EXT_KSYM && ext->ksym.type_id)
-			return true;
-	}
-
 	bpf_object__for_each_program(prog, obj) {
 		if (prog->load_strategy == BPF_PROG_LOAD_STRATEGY_DISABLED)
 			continue;
@@ -10080,8 +10070,14 @@ static int bpf_object__resolve_externs(struct bpf_object *obj,
 			return -EINVAL;
 	}
 	if (need_vmlinux_btf) {
-		err = bpf_object__resolve_ksyms_btf_id(obj);
-		if (err)
+		/*
+		 * No kernel BTF: typed ksyms stay unresolved, the loop below
+		 * rejects strong ones.
+		 */
+		err = bpf_object__load_vmlinux_btf(obj, true);
+		if (err && err != -ESRCH)
+			return err;
+		if (!err && bpf_object__resolve_ksyms_btf_id(obj))
 			return -EINVAL;
 	}
 	for (i = 0; i < obj->nr_extern; i++) {

-- 
2.56.1

