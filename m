From: Mike Bazov <mike.bazov@gmail.com>
Date: Wed, 02 Dec 2026 15:15:13 +0200
Subject: [PATCH bpf-next 1/4] bpf: Refuse struct_ops programs with a
 private stack in prog arrays
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-followup-rt-stops-v1-1-22562be9ddb0@gmail.com>
References: <20261202-followup-rt-stops-v1-0-22562be9ddb0@gmail.com>
In-Reply-To: <20261202-followup-rt-stops-v1-0-22562be9ddb0@gmail.com>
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
 linux-kernel@vger.kernel.org, Mike Bazov <mike.bazov@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796217344; l=1345;
 i=mike.bazov@gmail.com; s=gmail-20261116; h=from:subject:message-id;
 bh=Wa1r9ZiQ4SmqYMS6e15HHxwusc7JyIPGILpYpyrFLZg=;
 b=JHBy3h561h1fPxDjEcViYV7pWi+NkV4ulwz7YauCBb8ckegh0pCgTFKFzc/ZrMtVD8Badtot4
 PTCcg9CMBihB564YHo0KTLTvlqlWgW8tLmAHHWdPIneKFFj5OMLF4dY
X-Developer-Key: i=mike.bazov@gmail.com; a=ed25519;
 pk=Rr9fagn0pNA+bs8tgc6DXZpRAhl/maU6BeqkttIR7DA=
X-Endpoint-Received: by B4 Relay for mike.bazov@gmail.com/gmail-20261116 with auth_id=1544
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A struct_ops program gets a private stack only if the subsystem requests
one, and then its trampoline runs it with a recursion check, so two runs
of it on one CPU never share the stack. A tail call enters the program
past the trampoline. The caller is a struct_ops program of the same op
and has no private stack, since a program with a tail call gets none,
so it has no recursion check: two tasks on one CPU can be inside it and
both tail-call into the target, which then runs twice on the same
private stack.

Refuse a struct_ops program that uses a private stack as a prog array
element.

Fixes: 5bd36da1e37e ("bpf: Support private stack for struct_ops progs")
Suggested-by: Alexei Starovoitov <ast@kernel.org>
Signed-off-by: Mike Bazov <mike.bazov@gmail.com>
---
 kernel/bpf/arraymap.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/kernel/bpf/arraymap.c b/kernel/bpf/arraymap.c
index 508706d0c36..564a736275a 100644
--- a/kernel/bpf/arraymap.c
+++ b/kernel/bpf/arraymap.c
@@ -1044,6 +1044,7 @@ static void *prog_fd_array_get_ptr(struct bpf_map *map,
 		return prog;
 
 	if (prog->type == BPF_PROG_TYPE_EXT ||
+	    (prog->type == BPF_PROG_TYPE_STRUCT_OPS && prog->aux->jits_use_priv_stack) ||
 	    !bpf_prog_map_compatible(map, prog)) {
 		bpf_prog_put(prog);
 		return ERR_PTR(-EINVAL);

-- 
2.43.0

