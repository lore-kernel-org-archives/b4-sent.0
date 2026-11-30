From: Mike Bazov <mikeba@sentinelone.com>
Date: Mon, 30 Nov 2026 13:54:03 +0200
Subject: [PATCH bpf-next v4 3/6] bpf: Link the async run context without
 writing to it
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-bpf-preempt-v2-r2-v4-3-bd28389dfd64@sentinelone.com>
References: <20261130-bpf-preempt-v2-r2-v4-0-bd28389dfd64@sentinelone.com>
In-Reply-To: <20261130-bpf-preempt-v2-r2-v4-0-bd28389dfd64@sentinelone.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796039644; l=1426;
 i=mikeba@sentinelone.com; s=20261022; h=from:subject:message-id;
 bh=T6Po/AtnA73BLYv9gb2p8BR7Wr1612Ois/WK41tPGTA=;
 b=52+c66DqeZ2OU6ciTVbgsmM1P+RkqiRbStBQuKjpz7soDb3KHcuIwId8W2CW1WqcCWL5CDfvM
 Rr85luNbBEmCH7n4FWZD2c3IpsEoh6fKpJoPVxRrne4qNNawiurT0W3
X-Developer-Key: i=mikeba@sentinelone.com; a=ed25519;
 pk=DBXcQ0qoCkgacRsRwT1JU7oOWpWSYuTyLiXMfNLcP+A=
X-Endpoint-Received: by B4 Relay for mikeba@sentinelone.com/20261022 with auth_id=1284
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

bpf_run_async_cb() links bpf_async_run_ctx with bpf_set_run_ctx(). All
CPUs share that one frame. The next patch makes bpf_set_run_ctx() write
the outer frame into the frame it links, so callbacks that run on two
CPUs at once would overwrite each other's link, and a program that runs
inside a callback would follow it into another task's stack.

Set current->bpf_ctx directly instead, so that the frame is never
written. No functional change.

Signed-off-by: Mike Bazov <mikeba@sentinelone.com>
---
 kernel/bpf/helpers.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/kernel/bpf/helpers.c b/kernel/bpf/helpers.c
index f7ff82548f38..7156b4f41f43 100644
--- a/kernel/bpf/helpers.c
+++ b/kernel/bpf/helpers.c
@@ -1228,9 +1228,11 @@ struct bpf_run_ctx bpf_async_run_ctx;
 static void bpf_run_async_cb(struct bpf_prog *prog, bpf_callback_t callback_fn,
 			     struct bpf_map *map, void *key, void *value)
 {
-	struct bpf_run_ctx *old_ctx = bpf_set_run_ctx(&bpf_async_run_ctx);
+	struct bpf_run_ctx *old_ctx = READ_ONCE(current->bpf_ctx);
 	struct bpf_timed_may_goto saved;
 
+	/* All CPUs share bpf_async_run_ctx, so link it without writing to it */
+	WRITE_ONCE(current->bpf_ctx, &bpf_async_run_ctx);
 	bpf_timed_may_goto_save(prog, &saved);
 	callback_fn((u64)(long)map, (u64)(long)key, (u64)(long)value, 0, 0);
 	bpf_timed_may_goto_restore(prog, &saved);

-- 
2.43.0

