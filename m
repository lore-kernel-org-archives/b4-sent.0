From: Yihan Yang <yihany5@illinois.edu>
Date: Thu, 24 Dec 2026 00:50:34 -0600
Subject: [PATCH] KVM: Flush the pending dirty ring batch when bailing on a
 signal
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-k262-v1-1-ea98a5ce3d37@illinois.edu>
X-B4-Tracking: v=1; b=H4sIALnALGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMT3WwjMyPdZBNTE5Mk45REQ4skJaDSgqLUtMwKsDHRsbW1AKPduTp
 WAAAA
X-Change-ID: 20261224-k262-c4544b3da18b
To: pbonzini@redhat.com
Cc: kvm@vger.kernel.org, seanjc@google.com, stable@vger.kernel.org, 
 Yihan Yang <yihany5@illinois.edu>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798095046; l=5132;
 i=yihany5@illinois.edu; s=20261202; h=from:subject:message-id;
 bh=rlVs8MrjwIuFH2/D/hnovbpm5/PvJ9oNNV0R0RNEV9E=;
 b=xkPGHTMUeqC4CIT5k5RMs/7l5zVEA/cRd2y07pM86NwjllLuXOn+BxKHHlTH4kt04jabD05ZX
 1IpU6vm23d5BEFKmYRUaHiMGDLDK3yAX+6Va3deHaNpaAbRyiGwu3Vn
X-Developer-Key: i=yihany5@illinois.edu; a=ed25519;
 pk=ARRu2uE58lMxOa0a0T9PhX70oHN1wkRQMsWDfHrM3tE=
X-Endpoint-Received: by B4 Relay for yihany5@illinois.edu/20261202 with auth_id=1716
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

kvm_dirty_ring_reset() consumes a harvested entry (clears its flags,
advances reset_index and counts it in *nr_entries_reset) before the
entry's gfn is re-protected: gfns are collected in a batch, and the
batch is passed to kvm_reset_dirty_gfn() only when the next entry
cannot be merged into it, or by the final flush after the loop.  The
last batch is therefore always left for the final flush.

Commit 49005a2a3d2a ("KVM: Bail from the dirty ring reset flow if a
signal is pending") added a "return -EINTR" at the top of the loop.
That return skips the final flush, so if a signal is pending once at
least one entry has been consumed, the gfns in the current batch are
never re-protected, even though their entries are already marked
invalid and included in the count.  kvm_vm_ioctl_reset_dirty_pages()
then returns that count to userspace, which has no way to tell that
some of the entries it harvested were not reset: their flags are
already 0, and the -EINTR itself is not passed on.

Documentation/virt/kvm/api.rst says that after KVM_RESET_DIRTY_RINGS
"the kernel will reprotect those collected GFNs", and VMMs rely on it:
the page contents are read after the reset, and later writes are
expected to show up in the ring again.  For the dropped gfns the SPTEs
stay writable (or, with PML, keep their Dirty bit), so later guest
writes to those pages are not pushed to the ring until something else
write-protects or zaps the SPTE.  A VMM doing live migration can
therefore miss dirty pages and send stale page contents to the
destination.

Break out of the loop instead, so that the final flush handles the
pending batch, and return -EINTR after it.
kvm_vm_ioctl_reset_dirty_pages() still stops at the first ring that
returns an error and still returns the number of entries that were
consumed; with this change, every one of those entries has also been
re-protected.

Not changed here: if the signal arrives before all harvested entries
are consumed, the ioctl returns fewer entries than userspace harvested.
The remaining entries stay harvested and are reset by the next call,
so nothing is lost, but a VMM that requires the count to match what it
harvested (QEMU asserts this) still fails that check.

Found by checking the dirty ring reset, extracted to user space and
ported to Verus, against the property that every entry counted by the
reset has been passed to kvm_arch_mmu_enable_log_dirty_pt_masked().
In the extracted code, a signal arriving after some entries were
consumed left their gfns without re-protection; with this change no
consumed entry is left out in the same tests.

Tool use: this problem was found, and this patch and its changelog
were drafted, by an AI coding agent (Claude Opus) with the user-space
checks described above.  The patch was compiled and checked with
checkpatch.pl.

Reproduced in a VM (QEMU TCG, nested SVM; not real hardware): an L1
kernel at b40f3b02 runs KVM (kvm_amd), with npt=1 and npt=0.  A
stress test that dirties 512 pages per pass for 90 s while sending a
signal to the resetting thread about every microsecond saw 20 to 81
interrupted resets per run, and in every run guest writes in later
passes went unlogged, starting after 1 or 2 interrupted resets.
Without signals no write was missed.  With this patch, runs with 44
and 43 interrupted resets missed none.  These numbers come from this
artificial signal rate under TCG and say nothing about how often a
real VMM hits the window.

Fixes: 49005a2a3d2a ("KVM: Bail from the dirty ring reset flow if a signal is pending")
Cc: stable@vger.kernel.org
Signed-off-by: Yihan Yang <yihany5@illinois.edu>
---
 virt/kvm/dirty_ring.c | 13 ++++++++++---
 1 file changed, 10 insertions(+), 3 deletions(-)

diff --git a/virt/kvm/dirty_ring.c b/virt/kvm/dirty_ring.c
index e8ea7b1fe..fbd0c55c7 100644
--- a/virt/kvm/dirty_ring.c
+++ b/virt/kvm/dirty_ring.c
@@ -126,6 +126,7 @@ int kvm_dirty_ring_reset(struct kvm *kvm, struct kvm_dirty_ring *ring,
 	u64 cur_offset, next_offset;
 	unsigned long mask = 0;
 	struct kvm_dirty_gfn *entry;
+	int r = 0;
 
 	/*
 	 * Ensure concurrent calls to KVM_RESET_DIRTY_RINGS are serialized,
@@ -136,8 +137,14 @@ int kvm_dirty_ring_reset(struct kvm *kvm, struct kvm_dirty_ring *ring,
 	lockdep_assert_held(&kvm->slots_lock);
 
 	while (likely((*nr_entries_reset) < INT_MAX)) {
-		if (signal_pending(current))
-			return -EINTR;
+		/*
+		 * Don't return directly, harvested entries that were already
+		 * consumed may still be pending in the current batch.
+		 */
+		if (signal_pending(current)) {
+			r = -EINTR;
+			break;
+		}
 
 		entry = &ring->dirty_gfns[ring->reset_index & (ring->size - 1)];
 
@@ -227,7 +234,7 @@ int kvm_dirty_ring_reset(struct kvm *kvm, struct kvm_dirty_ring *ring,
 
 	trace_kvm_dirty_ring_reset(ring);
 
-	return 0;
+	return r;
 }
 
 void kvm_dirty_ring_push(struct kvm_vcpu *vcpu, u32 slot, u64 offset)

---
base-commit: dac9b004693f68b02a2848ead4a70c190233fdb2
change-id: 20261224-k262-c4544b3da18b

Best regards,
-- 
Yihan Yang <yihany5@illinois.edu>

