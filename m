MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-sched-ematch-v1-1-24c0efb35d6d@certik.com>
X-B4-Tracking: v=1; b=H4sIAHJsFGsC/yWMWwrCMBQFt1LutxfaBkXdiviRx4mJaCK5qQile
 zfRzxnOmZUEJULoPKxU8I4Sc2ow7QayQacbOLrGNI/zYZrHPYsNcIynrjawgvNe4ehPylC7vAp
 8/PxyF0qodP1LWcwdtvZQnxktYFN0sqErQXI15wd3T9v2BQBlzxOVAAAA
X-Change-ID: 20261205-sched-ematch-3edff3e8f93b
From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 05 Dec 2026 06:14:04 +0000
Subject: [PATCH net] net/sched: bound ematch container evaluation
To: netdev@vger.kernel.org
Cc: jhs@mojatatu.com, jiri@resnulli.us, davem@davemloft.net, 
 edumazet@kernel.org, kuba@kernel.org, pabeni@redhat.com, willemb@google.com, 
 horms@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796500594; l=2484;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=HyUhpzoAnWvV1eD0yy1ts/f0X/ZojUYrw/0C+Swj6YU=;
 b=r8K88gptPw8QOg4EyfJCcKFYJE9OPwR+En/2D9KKdQ9ceghfblXd7Ois0lzkOF6cokDbbCyjM
 syz+5mkU5DSCbDsY5ENqciNf/ZoIO4UT8eygM0e1wcuuWfzjr3aaGDx
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Several AND containers can point to the same later match sequence.
The ematch walker bounds nesting depth, but it visits that shared
sequence again after each container. A small filter tree can
therefore take exponential work to classify one packet.

An unprivileged user in a user and network namespace can create
such a tree through rtnetlink, and every packet that reaches the
filter then keeps its CPU busy in classification. Bound the number
of evaluated matches in proportion to the configured tree size and
return no match when the budget is exhausted. A tree without
shared or overlapping substructures remains within the budget.

A reproducer is available on request.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Matched net-tip x86_64 W=1 ematch.o builds: zero warnings.
KVM with mapped UID 1000: the nonshared control completed on both
images. The base shared-container trigger stalled with RCU traces
at 22 and 85 seconds and timed out at 100 seconds; patched completed
the same K=3, L=31 send in 0.000016 seconds.
Matched basic tdc: 47 passes and 13 shared failures on each image;
three needed unavailable skbedit and ten needed unavailable canid.
There were no patched-only failures.

This was found and the fix prepared with AI coding tools (OpenAI Codex
agents, with review by Claude). I went over the analysis and the patch
before signing off.

 net/sched/ematch.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/net/sched/ematch.c b/net/sched/ematch.c
index a8e06cf053c9..92e568c8e6c2 100644
--- a/net/sched/ematch.c
+++ b/net/sched/ematch.c
@@ -506,9 +506,12 @@ int __tcf_em_tree_match(struct sk_buff *skb, struct tcf_ematch_tree *tree,
 	int stackp = 0, match_idx = 0, res = 0;
 	struct tcf_ematch *cur_match;
 	int stack[CONFIG_NET_EMATCH_STACK];
+	unsigned int budget = 2 * tree->hdr.nmatches + CONFIG_NET_EMATCH_STACK;
 
 proceed:
 	while (match_idx < tree->hdr.nmatches) {
+		if (unlikely(!budget--))
+			goto match_limit;
 		cur_match = tcf_em_get_match(tree, match_idx);
 
 		if (tcf_em_is_container(cur_match)) {
@@ -546,6 +549,10 @@ int __tcf_em_tree_match(struct sk_buff *skb, struct tcf_ematch_tree *tree,
 
 	return res;
 
+match_limit:
+	net_warn_ratelimited("tc ematch: match limit exceeded\n");
+	return 0;
+
 stack_overflow:
 	net_warn_ratelimited("tc ematch: local stack overflow, increase NET_EMATCH_STACK\n");
 	return -1;
