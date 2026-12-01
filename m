From: Mike Bazov <mikeba@sentinelone.com>
Date: Tue, 01 Dec 2026 17:32:13 +0200
Subject: [PATCH bpf-next v5 2/5] bpf: Mark programs that keep per-CPU state
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-bpf-preempt-v2-r2-v5-2-a6bb30daae35@sentinelone.com>
References: <20261201-bpf-preempt-v2-r2-v5-0-a6bb30daae35@sentinelone.com>
In-Reply-To: <20261201-bpf-preempt-v2-r2-v5-0-a6bb30daae35@sentinelone.com>
To: bpf@vger.kernel.org, Alexei Starovoitov <ast@kernel.org>, 
 Daniel Borkmann <daniel@iogearbox.net>, Andrii Nakryiko <andrii@kernel.org>
Cc: Martin KaFai Lau <martin.lau@linux.dev>, 
 Eduard Zingerman <eddyz87@gmail.com>, 
 Kumar Kartikeya Dwivedi <memxor@gmail.com>, Song Liu <song@kernel.org>, 
 Yonghong Song <yonghong.song@linux.dev>, Jiri Olsa <jolsa@kernel.org>, 
 John Fastabend <john.fastabend@gmail.com>, 
 Emil Tsalapatis <emil@etsalapatis.com>, 
 Ihor Solodrai <ihor.solodrai@linux.dev>, 
 Steven Rostedt <rostedt@goodmis.org>, 
 Masami Hiramatsu <mhiramat@kernel.org>, 
 Mathieu Desnoyers <mathieu.desnoyers@efficios.com>, 
 JP Kobryn <jp.kobryn@linux.dev>, linux-trace-kernel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Mike Bazov <mikeba@sentinelone.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796139152; l=5020;
 i=mikeba@sentinelone.com; s=20261022; h=from:subject:message-id;
 bh=MAN4BsOQsF+2236yMU2IzLuGAdc8pvBefiw3r1JXMCY=;
 b=/XvuD2BIDcSsLT+0vXD7YcmiYwlIcPrf1vKF27XNnt1YpbtZ+iy646xblTyWBC8OhKbLcp3W4
 FfrQ57BZOzFBAlxc5CZDBA/sX0PhCsRov6mIyjTVUzbJRBKR2S0qV3m
X-Developer-Key: i=mikeba@sentinelone.com; a=ed25519;
 pk=DBXcQ0qoCkgacRsRwT1JU7oOWpWSYuTyLiXMfNLcP+A=
X-Endpoint-Received: by B4 Relay for mikeba@sentinelone.com/20261022 with auth_id=1284
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Once recursion is checked per task, a second task can enter a tracing or
raw tracepoint program while another task is preempted inside it on the
same CPU. Some programs rely on that not happening:

- A per-CPU map value that a program looked up stays its own until the
  run ends: programs use these maps as scratch space.
- A private stack is per CPU. Of the programs whose recursion check
  becomes per task, only struct_ops programs that request one have it.

Mark them at load time, so that their runs on a CPU can be kept apart.

Set prog->percpu_state when the verifier sees:

- a helper called with a per-CPU map, also through an inner map,
- the address of a per-CPU array value loaded directly,
- bpf_this_cpu_ptr() or bpf_per_cpu_ptr(),
- bpf_get_smp_processor_id(): the CPU id often indexes per-CPU slots
  that the program keeps itself, e.g. in a regular array,
- a tail call: the target runs in the caller's run and may use a
  per-CPU map,
- a private stack.

Only code the verifier walks counts: a per-CPU map referenced in a
branch that a constant in .rodata disables doesn't mark the program.

Timed may_goto doesn't mark a program: a marked program would run the
loop with preemption disabled, for up to 250 ms. Its budget is per-CPU
memory that the first insns of a run reset, so a run that preempts
another one can renew the other's budget. lsm, cgroup and uprobe progs,
and struct_ops progs without a private stack, already share the budget
this way.

No functional change: nothing reads the flag yet.

Trade-off: every program that calls bpf_get_smp_processor_id() is
marked, also one that only records the CPU id.

Signed-off-by: Mike Bazov <mikeba@sentinelone.com>
---
 include/linux/bpf.h   |  3 ++-
 kernel/bpf/verifier.c | 15 +++++++++++++++
 2 files changed, 17 insertions(+), 1 deletion(-)

diff --git a/include/linux/bpf.h b/include/linux/bpf.h
index 4f9c2bf64643..2dfd963a2703 100644
--- a/include/linux/bpf.h
+++ b/include/linux/bpf.h
@@ -2075,7 +2075,8 @@ struct bpf_prog {
 				call_get_func_ip:1, /* Do we call get_func_ip() */
 				call_session_cookie:1, /* Do we call bpf_session_cookie() */
 				tstamp_type_access:1, /* Accessed __sk_buff->tstamp_type */
-				sleepable:1;	/* BPF program is sleepable */
+				sleepable:1,	/* BPF program is sleepable */
+				percpu_state:1; /* Runs must not overlap on a CPU */
 	enum bpf_prog_type	type;		/* Type of BPF program */
 	enum bpf_attach_type	expected_attach_type; /* For some prog types */
 	u32			len;		/* Number of filter blocks */
diff --git a/kernel/bpf/verifier.c b/kernel/bpf/verifier.c
index d43b54caa9a1..dd35abb37a23 100644
--- a/kernel/bpf/verifier.c
+++ b/kernel/bpf/verifier.c
@@ -6158,6 +6158,7 @@ static int check_max_stack_depth(struct bpf_verifier_env *env)
 		if (round_up_stack_depth(env, si[s].stack_depth) >= BPF_PRIV_STACK_MIN_SIZE) {
 			si[s].priv_stack_mode = PRIV_STACK_ADAPTIVE;
 			env->prog->aux->jits_use_priv_stack = true;
+			env->prog->percpu_state = true;
 		}
 	}
 
@@ -13106,6 +13107,10 @@ static int check_helper_call(struct bpf_verifier_env *env, struct bpf_insn *insn
 	if (err)
 		return err;
 
+	/* A per-CPU value stays the run's own only while no other run starts on the CPU */
+	if (meta.map.ptr && bpf_map_is_percpu_map(meta.map.ptr->map_type))
+		env->prog->percpu_state = true;
+
 	err = record_func_map(env, &meta, func_id, insn_idx);
 	if (err)
 		return err;
@@ -13132,10 +13137,16 @@ static int check_helper_call(struct bpf_verifier_env *env, struct bpf_insn *insn
 
 	switch (func_id) {
 	case BPF_FUNC_tail_call:
+		/* The target runs without a recursion check of its own */
+		env->prog->percpu_state = true;
 		err = check_resource_leak(env, false, true, "tail_call");
 		if (err)
 			return err;
 		break;
+	case BPF_FUNC_get_smp_processor_id:
+		/* The CPU id often indexes per-CPU slots that the program keeps itself */
+		env->prog->percpu_state = true;
+		break;
 	case BPF_FUNC_get_local_storage:
 		/* check that flags argument in get_local_storage(map, flags) is 0,
 		 * this is required because get_local_storage() can't return an error.
@@ -13247,6 +13258,8 @@ static int check_helper_call(struct bpf_verifier_env *env, struct bpf_insn *insn
 		struct bpf_reg_state *reg = &regs[BPF_REG_1];
 		const struct btf_type *type;
 
+		env->prog->percpu_state = true;
+
 		if (reg->type & MEM_RCU) {
 			type = btf_type_by_id(reg->btf, reg->btf_id);
 			if (!type || !btf_type_is_struct(type)) {
@@ -19638,6 +19651,8 @@ static int check_ld_imm(struct bpf_verifier_env *env, struct bpf_insn *insn)
 		__mark_reg_known(dst_reg, aux->map_off);
 		dst_reg->type = PTR_TO_MAP_VALUE;
 		dst_reg->map_ptr = map;
+		if (bpf_map_is_percpu_map(map->map_type))
+			env->prog->percpu_state = true;
 		WARN_ON_ONCE(map->map_type != BPF_MAP_TYPE_INSN_ARRAY &&
 			     map->max_entries != 1);
 		/* We want reg->id to be same (0) as map_value is not distinct */

-- 
2.43.0

