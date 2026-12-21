From: =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
Date: Mon, 21 Dec 2026 10:29:01 -0300
Subject: [PATCH bpf-next 1/2] libbpf: Do not resolve typed ksyms through
 kallsyms
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261221-libbpf-typed-ksyms-kallsyms-v1-1-4bbeb7f63aa4@condado.dev>
References: <20261221-libbpf-typed-ksyms-kallsyms-v1-0-4bbeb7f63aa4@condado.dev>
In-Reply-To: <20261221-libbpf-typed-ksyms-kallsyms-v1-0-4bbeb7f63aa4@condado.dev>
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
 linux-kernel@vger.kernel.org, tweek@google.com, Hao Luo <haoluo@google.com>, 
 =?utf-8?q?Geyslan_Greg=C3=B3rio?= <gg@condado.dev>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859740; l=2115;
 i=gg@condado.dev; s=20261205; h=from:subject:message-id;
 bh=4fDGAv6uAye2vduRa3qQni+KnU5QC3M45mUFNgQhxBE=;
 b=yi5CwSKrH5XoEOo0BRcrm4jByH13agw/yBNYPnKdEnP/gaP3Jpokse9RXy7S9bxrRm+aPDCwM
 eh0Zc9K+IH4D5iqPAy7VB1P+Yp5OGmf0088QNL3IJ4fdj8uvX4TUFs0
X-Developer-Key: i=gg@condado.dev; a=ed25519;
 pk=iqdtnNU73f31AFToNb/1HhaWgNZlFWKaIzcm7iTVwI4=
X-Endpoint-Received: by B4 Relay for gg@condado.dev/20261205 with auth_id=1757
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

libbpf reads /proc/kallsyms when an object has a typeless ksym, and
kallsyms_cb() marks every variable ksym it finds there as set, typed
ones too. Typed ksyms are resolved through kernel BTF, and the
relocation of a typed ksym that is set uses its BTF id only.

Kernel BTF describes only per-CPU variables: scripts/Makefile.btf does
not ask pahole for global_var. A weak typed ksym of any other variable
is left unresolved by bpf_object__resolve_ksym_var_btf_id(). If
kallsyms has a symbol of that name, the extern is set all the same, and
it is relocated as BPF_PSEUDO_BTF_ID with id 0. The verifier rejects
the program:

  pseudo btf_id 0 in ldimm64 isn't KIND_VAR or KIND_FUNC

For example:

  extern const struct task_struct init_task __ksym __weak;
  extern const void bpf_prog_active __ksym;

Have kallsyms_cb() skip typed ksyms. A function ksym always has a type,
so this replaces the check that skipped functions. A weak typed
variable missing from kernel BTF now reads as absent, as it already
does in an object with no typeless ksym.

Fixes: 2211c825e7b6 ("libbpf: Support weak typed ksyms.")
Signed-off-by: Geyslan Gregório <gg@condado.dev>
---
 tools/lib/bpf/libbpf.c | 8 +++++---
 1 file changed, 5 insertions(+), 3 deletions(-)

diff --git a/tools/lib/bpf/libbpf.c b/tools/lib/bpf/libbpf.c
index 1efdd4bf1a9a..c5500656280b 100644
--- a/tools/lib/bpf/libbpf.c
+++ b/tools/lib/bpf/libbpf.c
@@ -9804,7 +9804,6 @@ static int kallsyms_cb(unsigned long long sym_addr, char sym_type,
 		       const char *sym_name, void *ctx)
 {
 	struct bpf_object *obj = ctx;
-	const struct btf_type *t;
 	struct extern_desc *ext;
 	const char *res;
 
@@ -9816,8 +9815,11 @@ static int kallsyms_cb(unsigned long long sym_addr, char sym_type,
 	if (!ext || ext->type != EXT_KSYM)
 		return 0;
 
-	t = btf__type_by_id(obj->btf, ext->btf_id);
-	if (!btf_is_var(t))
+	/*
+	 * Typed ksyms, variables and functions, are resolved through kernel
+	 * BTF only.
+	 */
+	if (ext->ksym.type_id)
 		return 0;
 
 	if (ext->is_set && ext->ksym.addr != sym_addr) {

-- 
2.56.1

