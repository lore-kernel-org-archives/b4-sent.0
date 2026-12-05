From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.18.y 0/2] ipv6: flowlabel: enforce the flowlabel budget
 per network namespace
Date: Sat, 05 Dec 2026 11:58:20 +0000
Message-Id: <20261205-flowlabel-618b-v1-0-d81e833c0c60@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAFz8E2sC/1WNyw7CIBREf6W5a6lcYpH4K40LHrcWQ8BAfaXpv
 wu6cjknM2dWKJQ9FTh1K2R6+OJTrAF3HdhZxwsx72oGwYVEwQc2hfQM2lBgEpVh/IjCHaQa0Am
 oo1umyb++whFkj6p/w/nHy91cyS7N1ppGF2Im62jnhgpFt6QUWOP7/xfYtg+vwSC8qQAAAA==
X-Change-ID: 20261205-flowlabel-618b-0712d46851d2
In-Reply-To: <2026051901-actress-ambition-70c4@gregkh>
References: <2026051901-actress-ambition-70c4@gregkh>
To: stable@vger.kernel.org
Cc: maoyi.xie@ntu.edu.sg, kuba@kernel.org, willemb@google.com, 
 netdev@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796471900; l=1392;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=QjvD3HMPyudrgX31vWdodRP62ey/DRQ4JRneOqlpRhg=;
 b=XLSE2GFcn/Tx/B+7HJXpa8yuvyCfhAV1IccpLeZaTR2knHtaMCzRikyL0lFAW9M0J0DsYZ64D
 tXEN8OoA1OrCzew1JEPm2jqQXClxgtfG6Tkq5UJxaezXnhaMciMtIe9
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These two fixes failed to apply to 6.18.y. 7.3.y has both.

Patch 1 is a clean pick and the prerequisite for patch 2. It moves
ip6_fl_lock out of fl_intern() so mem_check() runs under the same lock.
Patch 2 keeps 6.18.y's ipmr_seq declaration in netns_ipv6 next to the
new flowlabel_count; the code changes match upstream.

Tested on v6.18.66:
- x86_64 allmodconfig W=1 builds of net/ipv6/ip6_flowlabel.o and
  net/ipv6/ip6mr.o, base vs patched, no new warnings
- base and patched kernels under QEMU/KVM: the six cases in
  tools/testing/selftests/net/ipv6_flowlabel.sh pass on both, including
  the ping-socket cases. The new per-netns limit and concurrent
  allocation were checked in the source, not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Maoyi Xie (2):
      ipv6: flowlabel: take ip6_fl_lock across mem_check and fl_intern
      ipv6: flowlabel: enforce per-netns limit for unprivileged callers

 include/net/netns/ipv6.h |  1 +
 net/ipv6/ip6_flowlabel.c | 46 +++++++++++++++++++++++++++++++---------------
 2 files changed, 32 insertions(+), 15 deletions(-)
---
base-commit: 2c7bb1d0212c23234a9f85123eb7a36eecc76776
change-id: 20261205-flowlabel-618b-0712d46851d2

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

