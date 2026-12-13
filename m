From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 01:59:20 +0100
Subject: [PATCH] KVM: x86/xen: Use HRTIMER_MODE_ABS for Xen timer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kvm-xen-use-soft-hrtimer-mode-v1-1-365020da8258@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSw6CMBAA0KuQWTuJLQE/VzEsKkxlNG3NTCEkh
 LtbcPk2bwUlYVK4VysIzaycYoE5VdCPLr4IeSgGe7atsabGzxxwoYiTEmryGUfJHEgwpIHwcmu
 v3tumdq6BcnyFPC/H/+j+1un5pj7vKWzbDyvhCBKBAAAA
X-Change-ID: 20261213-kvm-xen-use-soft-hrtimer-mode-7968ff253aa5
To: David Woodhouse <dwmw2@infradead.org>, Paul Durrant <paul@xen.org>, 
 Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, 
 Sebastian Andrzej Siewior <bigeasy@linutronix.de>, 
 Clark Williams <clrkwllms@kernel.org>, Steven Rostedt <rostedt@goodmis.org>
Cc: kvm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-rt-devel@lists.linux.dev, 
 syzbot+e42793f1299e53beb2ee@syzkaller.appspotmail.com, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797123560; l=2220;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=U3bGnd7AuiF6M/N1NCOl/wMEKAPQDgRbbRlBA8ot3bE=;
 b=Oq+ZglEb+8U4L3+LiApfLI5vVBhpEpY7EvFosnr8pf65Gu2wz2K+Ce3ZkaS+7D1RwT1QQq+By
 RJYZ22s7s2pCmKwDTIOnvuEILmmvka7IC8ModedIUUmmQhnEyWoOvBl
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xen_timer_callback() calls kvm_xen_set_evtchn_fast(), which acquires
gpc->lock via read_lock_irqsave(). Under PREEMPT_RT, rwlock_t is a
sleeping lock and cannot be acquired from hardirq context, triggering:

  BUG: sleeping function called from invalid context at kernel/locking/spinlock_rt.c:248

Use HRTIMER_MODE_ABS instead of HRTIMER_MODE_ABS_HARD so that the timer
callback runs in softirq context on PREEMPT_RT (matching the Hyper-V
stimer and PIT timers), while preserving hardirq execution on non-RT
kernels.

Reported-by: syzbot+e42793f1299e53beb2ee@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=e42793f1299e53beb2ee
Fixes: 77c9b9dea4fb ("KVM: x86/xen: Use fast path for Xen timer delivery")
Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 arch/x86/kvm/xen.c | 6 +++---
 1 file changed, 3 insertions(+), 3 deletions(-)

diff --git a/arch/x86/kvm/xen.c b/arch/x86/kvm/xen.c
index 6aa00f746..952e9cc2c 100644
--- a/arch/x86/kvm/xen.c
+++ b/arch/x86/kvm/xen.c
@@ -307,7 +307,7 @@ static void kvm_xen_start_timer(struct kvm_vcpu *vcpu, u64 guest_abs,
 	else
 		hrtimer_start(&vcpu->arch.xen.timer,
 			      ktime_add_ns(kernel_now, delta),
-			      HRTIMER_MODE_ABS_HARD);
+			      HRTIMER_MODE_ABS);
 }
 
 static void kvm_xen_stop_timer(struct kvm_vcpu *vcpu)
@@ -1294,7 +1294,7 @@ int kvm_xen_vcpu_get_attr(struct kvm_vcpu *vcpu, struct kvm_xen_vcpu_attr *data)
 		 */
 		if (vcpu->arch.xen.timer_expires)
 			hrtimer_start_expires(&vcpu->arch.xen.timer,
-					      HRTIMER_MODE_ABS_HARD);
+					      HRTIMER_MODE_ABS);
 
 		r = 0;
 		break;
@@ -2371,7 +2371,7 @@ void kvm_xen_init_vcpu(struct kvm_vcpu *vcpu)
 
 	timer_setup(&vcpu->arch.xen.poll_timer, cancel_evtchn_poll, 0);
 	hrtimer_setup(&vcpu->arch.xen.timer, xen_timer_callback, CLOCK_MONOTONIC,
-		      HRTIMER_MODE_ABS_HARD);
+		      HRTIMER_MODE_ABS);
 
 	kvm_gpc_init(&vcpu->arch.xen.runstate_cache, vcpu->kvm);
 	kvm_gpc_init(&vcpu->arch.xen.runstate2_cache, vcpu->kvm);

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-kvm-xen-use-soft-hrtimer-mode-7968ff253aa5

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

