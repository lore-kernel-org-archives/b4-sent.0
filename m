From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 23:40:27 +0000
Subject: [PATCH 3/6] libceph: support CRUSH MSR rules
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-crush-msr-v1-3-6ac953081b7b@uk.ibm.com>
References: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
In-Reply-To: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=30507;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=NRC/b364BxXV1JBsB061tvxc1EUn7VcthvzTcWtj8bs=;
 b=j2BhVafuwsxutJ7V3nCgcAFcIJ1wmBSuwqBz+YHR1tlo5YDE5hGsXH35TSBm53V96TYyqs/sQ
 oHQ3g0cveqKD8tE1gzXjfOyizNnkw3uzmW2m+bL1/ndciOLNWmyIlQP
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

MSR (multi-step retry) rules, added in Squid, describe a descent of
several CHOOSE_MSR steps and retry the whole descent when a leaf is out
or collides, rather than only the last step.  The mapper doesn't know
the CHOOSE_MSR step, so a PG of a pool with an MSR_FIRSTN or MSR_INDEP
rule maps to nothing.

Port crush_msr_do_rule() and its helpers from Ceph's src/crush/mapper.c
and dispatch the MSR rule types to it from crush_do_rule().  Mappings
are the same as Ceph's, with three changes for the kernel:

- crush_msr_choose() keeps its per-stride undo list in the CRUSH
  workspace instead of a variable-length array on the stack, so
  crush_work_size() reserves two vectors per CHOOSE_MSR step and
  moves out of line.
- An EMIT block of more than 16 CHOOSE_MSR steps is treated as
  malformed and maps to nothing, which bounds the recursion.
- An empty bucket ends a descent like an out device, where Ceph's
  mapper hits BUG_ON().

Checked against Ceph's mapper on 800 random straw2 maps (3.7 million
mappings), with weight sets and with out and partly weighted devices.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 include/linux/crush/mapper.h |   6 +-
 net/ceph/crush/mapper.c      | 872 ++++++++++++++++++++++++++++++++++++++++++-
 2 files changed, 857 insertions(+), 21 deletions(-)

diff --git a/include/linux/crush/mapper.h b/include/linux/crush/mapper.h
index f9b99232f5a1..bdd86d24d841 100644
--- a/include/linux/crush/mapper.h
+++ b/include/linux/crush/mapper.h
@@ -23,11 +23,7 @@ int crush_do_rule(const struct crush_map *map,
  * then allocate this much on its own, either on the stack, in a
  * per-thread long-lived buffer, or however it likes.
  */
-static inline size_t crush_work_size(const struct crush_map *map,
-				     int result_max)
-{
-	return map->working_size + result_max * 3 * sizeof(__u32);
-}
+size_t crush_work_size(const struct crush_map *map, int result_max);
 
 void crush_init_workspace(const struct crush_map *map, void *v);
 
diff --git a/net/ceph/crush/mapper.c b/net/ceph/crush/mapper.c
index 2c1e032cb43b..6a1f5c9615b1 100644
--- a/net/ceph/crush/mapper.c
+++ b/net/ceph/crush/mapper.c
@@ -905,22 +905,12 @@ void crush_init_workspace(const struct crush_map *map, void *v)
 	BUG_ON(v - (void *)w != map->working_size);
 }
 
-/**
- * crush_do_rule - calculate a mapping with the given input and rule
- * @map: the crush_map
- * @ruleno: the rule id
- * @x: hash input
- * @result: pointer to result vector
- * @result_max: maximum result size
- * @weight: weight vector (for map leaves)
- * @weight_max: size of weight vector
- * @cwin: pointer to at least crush_work_size() bytes of memory
- * @choose_args: weights and ids for each known bucket
- */
-int crush_do_rule(const struct crush_map *map,
-		  int ruleno, int x, int *result, int result_max,
-		  const __u32 *weight, int weight_max,
-		  void *cwin, const struct crush_choose_arg *choose_args)
+static int crush_do_rule_no_retry(const struct crush_map *map,
+				  int ruleno, int x, int *result,
+				  int result_max,
+				  const __u32 *weight, int weight_max,
+				  void *cwin,
+				  const struct crush_choose_arg *choose_args)
 {
 	int result_len;
 	struct crush_work *cw = cwin;
@@ -1119,3 +1109,853 @@ int crush_do_rule(const struct crush_map *map,
 
 	return result_len;
 }
+
+/*
+ * crush_msr_choose() recurses once per CHOOSE_MSR step of an EMIT
+ * block.  Blocks with more steps than this are treated as malformed.
+ */
+#define CRUSH_MSR_MAX_CHOOSE_STEPS	16
+
+/* invariant through crush_msr_do_rule invocation */
+struct crush_msr_input {
+	const struct crush_map *map;
+	const struct crush_rule *rule;
+
+	const unsigned int result_max;
+
+	const unsigned int weight_len;
+	const __u32 *weights;
+
+	const int map_input;
+	const struct crush_choose_arg *choose_args;
+
+	const unsigned int msr_descents;
+	const unsigned int msr_collision_tries;
+};
+
+/* encapsulates work space, invariant within an EMIT block */
+struct crush_msr_workspace {
+	const unsigned int start_stepno;
+	const unsigned int end_stepno;
+
+	const unsigned int result_len;
+
+	const struct crush_work *crush_work;
+
+	/* int[end_stepno - start_stepno][result_len] */
+	int *step_vecs;
+	/* same shape, see crush_msr_choose() */
+	int *undo_vecs;
+};
+
+/*
+ * Encapsulates output space.  Successive results through a
+ * crush_msr_do_rule invocation are placed into *out.
+ */
+struct crush_msr_output {
+	const unsigned int result_len;
+	unsigned int returned_so_far;
+	int *out;
+};
+
+static int *crush_msr_step_vec(const struct crush_msr_workspace *ws,
+			       unsigned int stepno)
+{
+	return ws->step_vecs + (stepno - ws->start_stepno) * ws->result_len;
+}
+
+static int *crush_msr_undo_vec(const struct crush_msr_workspace *ws,
+			       unsigned int stepno)
+{
+	return ws->undo_vecs + (stepno - ws->start_stepno) * ws->result_len;
+}
+
+/*
+ * Scans possibly empty sequence of CRUSH_RULE_SET_MSR_* steps at the
+ * start of the rule.  Returns index of next step.  Populates
+ * *msr_descents and *msr_collision_tries (if non-null) with last
+ * matching step.
+ */
+static unsigned int
+crush_msr_scan_config_steps(const struct crush_rule_step *steps,
+			    unsigned int step_len,
+			    unsigned int *msr_descents,
+			    unsigned int *msr_collision_tries)
+{
+	unsigned int stepno;
+
+	for (stepno = 0; stepno < step_len; ++stepno) {
+		const struct crush_rule_step *step = &steps[stepno];
+
+		switch (step->op) {
+		case CRUSH_RULE_SET_MSR_DESCENTS:
+			if (msr_descents)
+				*msr_descents = step->arg1;
+			break;
+		case CRUSH_RULE_SET_MSR_COLLISION_TRIES:
+			if (msr_collision_tries)
+				*msr_collision_tries = step->arg1;
+			break;
+		default:
+			return stepno;
+		}
+	}
+	return stepno;
+}
+
+static void crush_msr_clear_workspace(struct crush_msr_workspace *ws)
+{
+	unsigned int stepno, i;
+
+	for (stepno = ws->start_stepno; stepno < ws->end_stepno; ++stepno) {
+		int *vec = crush_msr_step_vec(ws, stepno);
+
+		for (i = 0; i < ws->result_len; ++i)
+			vec[i] = CRUSH_ITEM_UNDEF;
+	}
+}
+
+/*
+ * Validates an EMIT block of the form (TAKE CHOOSE_MSR* EMIT) starting
+ * at @stepno.  If the sequence is valid, populates @total_children with
+ * the width of the mapping from the choose steps and @next_emit with
+ * the index of the EMIT step.  Returns 0 if valid, -1 otherwise.
+ */
+static int crush_msr_scan_next(const struct crush_rule *rule,
+			       unsigned int result_max,
+			       unsigned int stepno,
+			       unsigned int *total_children,
+			       unsigned int *next_emit)
+{
+	if (stepno + 1 >= rule->len) {
+		dprintk("stepno too large\n");
+		return -1;
+	}
+	if (rule->steps[stepno].op != CRUSH_RULE_TAKE) {
+		dprintk("first rule not CRUSH_RULE_TAKE\n");
+		return -1;
+	}
+	++stepno;
+
+	if (total_children)
+		*total_children = 1;
+	for (; stepno < rule->len; ++stepno) {
+		const struct crush_rule_step *curstep = &rule->steps[stepno];
+
+		if (curstep->op == CRUSH_RULE_EMIT)
+			break;
+		if (curstep->op != CRUSH_RULE_CHOOSE_MSR) {
+			dprintk("found non-choose non-emit step %d\n", stepno);
+			return -1;
+		}
+		if (total_children)
+			*total_children *= curstep->arg1 ? curstep->arg1
+							 : result_max;
+	}
+	if (stepno >= rule->len) {
+		dprintk("did not find emit\n");
+		return -1;
+	}
+	if (next_emit)
+		*next_emit = stepno;
+	return 0;
+}
+
+/*
+ * MSR rules must have the form:
+ * 1) Possibly empty sequence of CRUSH_RULE_SET_MSR_* steps
+ * 2) A sequence of EMIT blocks of the form (TAKE CHOOSE_MSR* EMIT)
+ *
+ * Replicates the scan behavior of crush_msr_do_rule and populates
+ * @max_steps with the length of the longest sequence of CHOOSE_MSR
+ * steps seen before the end of the rule or the first invalid block.
+ * Returns 0 if valid, -1 otherwise.
+ */
+static int crush_msr_scan_rule(const struct crush_rule *rule,
+			       unsigned int result_max,
+			       unsigned int *max_steps)
+{
+	unsigned int next_stepno;
+
+	*max_steps = 0;
+	next_stepno = crush_msr_scan_config_steps(rule->steps, rule->len,
+						  NULL, NULL);
+	while (next_stepno < rule->len) {
+		unsigned int next_emit_stepno;
+		int r;
+
+		r = crush_msr_scan_next(rule, result_max, next_stepno,
+					NULL, &next_emit_stepno);
+		if (r < 0)
+			return r;
+
+		*max_steps = max(*max_steps,
+				 next_emit_stepno - (next_stepno + 1));
+		next_stepno = next_emit_stepno + 1;
+	}
+	return 0;
+}
+
+/* Returns true if all leaf slots in [start, end) are mapped */
+static int
+crush_msr_leaf_vec_populated(const struct crush_msr_workspace *workspace,
+			     unsigned int start, unsigned int end)
+{
+	/*
+	 * we check the last step vector here because output
+	 * won't be ordered by index for FIRSTN rules
+	 */
+	const int *leaf_vec = crush_msr_step_vec(workspace,
+						 workspace->end_stepno - 1);
+	unsigned int i;
+
+	for (i = start; i < end; ++i) {
+		if (leaf_vec[i] == CRUSH_ITEM_UNDEF)
+			return 0;
+	}
+	return 1;
+}
+
+/* Returns r value to pass to crush based on index, tries and local tries */
+static unsigned int crush_msr_get_retry_value(unsigned int result_max,
+					      unsigned int index,
+					      unsigned int msr_descents,
+					      unsigned int msr_collision_tries)
+{
+	const unsigned int total_index = (msr_descents * result_max) + index;
+
+	return (total_index << 16) + msr_collision_tries;
+}
+
+/*
+ * Descend from @bucket until we either hit a leaf or an interior node
+ * of type @type.  Returns CRUSH_ITEM_NONE if the descent runs into an
+ * empty or missing bucket.
+ */
+static int crush_msr_descend(const struct crush_msr_input *input,
+			     const struct crush_msr_workspace *workspace,
+			     const struct crush_bucket *bucket,
+			     int type,
+			     unsigned int tryno,
+			     unsigned int local_tryno,
+			     unsigned int index)
+{
+	dprintk(" %s type %d tryno %d local_tryno %d index %d\n",
+		__func__, type, tryno, local_tryno, index);
+	while (1) {
+		int child_bucket_candidate;
+
+		if (bucket->size == 0)
+			return CRUSH_ITEM_NONE;
+
+		child_bucket_candidate = crush_bucket_choose(
+			bucket,
+			workspace->crush_work->work[-1 - bucket->id],
+			input->map_input,
+			crush_msr_get_retry_value(input->result_max,
+						  index, tryno, local_tryno),
+			(input->choose_args ?
+			 &input->choose_args[-1 - bucket->id] : NULL),
+			index);
+
+		if (child_bucket_candidate >= 0)
+			return child_bucket_candidate;
+
+		bucket = crush_get_bucket(input->map, child_bucket_candidate);
+		if (!bucket)
+			return CRUSH_ITEM_NONE;
+		if (bucket->type == type)
+			return child_bucket_candidate;
+	}
+}
+
+/*
+ * Checks whether @candidate is a valid choice given buckets already
+ * mapped for step @stepno.
+ *
+ * If candidate has already been mapped for a position in
+ * [include_start, include_end), candidate is valid.
+ *
+ * Else, if candidate has already been mapped for a position in
+ * [exclude_start, exclude_end), candidate is invalid.
+ *
+ * Otherwise, candidate is valid.
+ *
+ * [exclude_start, exclude_end) must contain [include_start, include_end).
+ */
+static int
+crush_msr_valid_candidate(const struct crush_msr_workspace *workspace,
+			  unsigned int stepno,
+			  unsigned int exclude_start,
+			  unsigned int exclude_end,
+			  unsigned int include_start,
+			  unsigned int include_end,
+			  int candidate)
+{
+	const int *vec = crush_msr_step_vec(workspace, stepno);
+	unsigned int i;
+
+	for (i = exclude_start; i < exclude_end; ++i) {
+		if (vec[i] == candidate) {
+			if (i >= include_start && i < include_end) {
+				dprintk(" %s: candidate %d already chosen for stride\n",
+					__func__, candidate);
+				return 1;
+			}
+			dprintk(" %s: candidate %d collision\n",
+				__func__, candidate);
+			return 0;
+		}
+	}
+	dprintk(" %s: candidate %d no collision\n", __func__, candidate);
+	return 1;
+}
+
+/*
+ * Push @candidate onto the collision set for the stride
+ * [stride_start, stride_end) of step @stepno.  Returns 1 if added,
+ * 0 if it was already present (or the stride is unexpectedly full).
+ */
+static int crush_msr_push_used(const struct crush_msr_workspace *workspace,
+			       unsigned int stepno,
+			       unsigned int stride_start,
+			       unsigned int stride_end,
+			       int candidate)
+{
+	int *vec = crush_msr_step_vec(workspace, stepno);
+	unsigned int i;
+
+	for (i = stride_start; i < stride_end; ++i) {
+		if (vec[i] == candidate) {
+			return 0;
+		} else if (vec[i] == CRUSH_ITEM_UNDEF) {
+			vec[i] = candidate;
+			return 1;
+		}
+	}
+	return 0;
+}
+
+/*
+ * Pop @candidate, which must be the most recently pushed element, from
+ * the collision set for the stride [stride_start, stride_end) of step
+ * @stepno.
+ */
+static void crush_msr_pop_used(const struct crush_msr_workspace *workspace,
+			       unsigned int stepno,
+			       unsigned int stride_start,
+			       unsigned int stride_end,
+			       int candidate)
+{
+	int *vec = crush_msr_step_vec(workspace, stepno);
+	unsigned int i;
+
+	for (i = stride_end; i > stride_start;) {
+		--i;
+		if (vec[i] != CRUSH_ITEM_UNDEF) {
+			if (vec[i] == candidate)
+				vec[i] = CRUSH_ITEM_UNDEF;
+			return;
+		}
+	}
+}
+
+/*
+ * Outputs mapping result for @position.  FIRSTN outputs in output
+ * order, INDEP outputs into the specified position.
+ */
+static void crush_msr_emit_result(struct crush_msr_output *output,
+				  int rule_type,
+				  unsigned int position,
+				  int result)
+{
+	if (position >= output->result_len ||
+	    output->returned_so_far >= output->result_len)
+		return;
+
+	if (rule_type == CRUSH_RULE_TYPE_MSR_FIRSTN) {
+		if (output->out[output->returned_so_far] != CRUSH_ITEM_NONE)
+			return;
+		output->out[(output->returned_so_far)++] = result;
+	} else {
+		if (output->out[position] != CRUSH_ITEM_NONE)
+			return;
+		output->out[position] = result;
+		++output->returned_so_far;
+	}
+	dprintk(" emit: %d, returned_so_far: %d\n",
+		result, output->returned_so_far);
+}
+
+/*
+ * Performs mapping for a single EMIT block containing CHOOSE_MSR steps
+ * [current_stepno, end_stepno) into mapping indices
+ * [start_index, end_index).
+ *
+ * Like chooseleaf, crush_msr_choose is essentially depth-first -- it
+ * chooses an item and all of the descendents under that item before
+ * moving to the next item.  Each choose step in the block gets its own
+ * workspace for collision detection.
+ *
+ * crush_msr_choose (and its recursive calls) will locally retry any
+ * bucket selections that produce a collision (up to msr_collision_tries
+ * times), but won't retry if it hits an out osd -- that's handled by
+ * calling back into crush_msr_choose up to msr_descents times.
+ *
+ * @total_descendants is the number of children implied by the step
+ * sequence, may be larger than end_index - start_index.
+ */
+static unsigned int
+crush_msr_choose(const struct crush_msr_input *input,
+		 const struct crush_msr_workspace *workspace,
+		 struct crush_msr_output *output,
+		 const struct crush_bucket *bucket,
+		 unsigned int total_descendants,
+		 unsigned int start_index, unsigned int end_index,
+		 unsigned int current_stepno, unsigned int end_stepno,
+		 unsigned int tryno)
+{
+	const struct crush_rule_step *curstep;
+	unsigned int num_strides, stride_length;
+	unsigned int stride_start, stride_end, stride_index;
+	unsigned int mapped = 0;
+	int *undo;
+
+	dprintk("%s: bucket %d, start_index %d, end_index %d\n",
+		__func__, bucket->id, start_index, end_index);
+
+	if (current_stepno >= end_stepno ||
+	    end_stepno > workspace->end_stepno ||
+	    current_stepno < workspace->start_stepno ||
+	    end_index > workspace->result_len)
+		return 0;
+	curstep = &input->rule->steps[current_stepno];
+	if (curstep->op != CRUSH_RULE_CHOOSE_MSR)
+		return 0;
+
+	/*
+	 * This call into crush_msr_choose is responsible, ultimately, for
+	 * populating indices [start_index, end_index).  We do this by
+	 * dividing that range into a set of strides specified in the
+	 * step -- choosemsr 4 host would dictate that the range be divided
+	 * into 4 strides.
+	 *
+	 * If the full rule is
+	 *
+	 * ...
+	 * step take root
+	 * step choosemsr 4 host
+	 * step choosemsr 2 osd
+	 * step emit
+	 *
+	 * total_descendants for the initial call would be 8 (4*2) with
+	 * num_strides = 4 (4 hosts) and stride_length = 2 (2 osds per
+	 * host).  For the recursive calls, total_descendants would be 2
+	 * (8 / 4), stride_length would be 1 and num_strides would be 2.
+	 */
+
+	/* choosemsr 0 host should select result_max hosts */
+	num_strides = curstep->arg1 ? curstep->arg1 : input->result_max;
+
+	/* total_descendants is the product of the steps in the block */
+	if (!num_strides || total_descendants % num_strides)
+		return 0;
+	stride_length = total_descendants / num_strides;
+	if (!stride_length)
+		return 0;
+
+	/*
+	 * MSR steps like
+	 *
+	 * step choosemsr 4 host
+	 *
+	 * guarantee that the output mapping will be divided into at least
+	 * 4 hosts, not exactly 4 hosts.  We achieve this by ensuring that
+	 * the sets of hosts for each stride are disjoint -- a host selected
+	 * for stride 0 will not be used for any other stride.
+	 *
+	 * However, a single stride might end up using more than one host.
+	 * If an OSD on a host is marked out, crush_msr_choose will simply
+	 * skip that index when it hits it.  crush_msr_do_rule will then
+	 * call back into crush_msr_choose and eventually find another OSD
+	 * either on the same host or on another one not already used in
+	 * another stride.  For this reason, a single stride may need to
+	 * remember up to stride_length entries for collision detection
+	 * purposes.
+	 *
+	 * Unfortunately, we only have stride_length entries to work with
+	 * in workspace.  Thus, prior to returning from crush_msr_choose,
+	 * we remove entries that didn't actually result in a mapping.  We
+	 * use the following undo vector to achieve this -- any strides that
+	 * didn't result in a successful mapping are set in undo to be undone
+	 * immediately prior to returning.
+	 *
+	 * Why prior to returning and not immediately?  Selecting a bucket in
+	 * a stride impacts subsequent choices as they may have collided.  In
+	 * order to limit the impact of marking an OSD out, we treat it as
+	 * collidable until the next pass.
+	 *
+	 * The undo entry for a stride lives at the stride's first index in
+	 * this step's undo vector.
+	 */
+	undo = crush_msr_undo_vec(workspace, current_stepno);
+	for (stride_start = start_index; stride_start < end_index;
+	     stride_start = stride_end) {
+		stride_end = stride_start +
+			min(stride_length, end_index - stride_start);
+		undo[stride_start] = CRUSH_ITEM_UNDEF;
+	}
+
+	dprintk("%s: bucket %d, start %d, end %d, stride_length %d\n",
+		__func__, bucket->id, start_index, end_index, stride_length);
+
+	stride_index = 0;
+	for (stride_start = start_index; stride_start < end_index;
+	     stride_start = stride_end, ++stride_index) {
+		unsigned int local_tryno;
+		int child_bucket_candidate = CRUSH_ITEM_NONE;
+		int found = 0;
+		int pushed;
+
+		stride_end = stride_start +
+			min(stride_length, end_index - stride_start);
+
+		/* all descendants for this stride have been mapped already */
+		if (crush_msr_leaf_vec_populated(workspace, stride_start,
+						 stride_end))
+			continue;
+
+		for (local_tryno = 0;
+		     local_tryno < input->msr_collision_tries;
+		     ++local_tryno) {
+			child_bucket_candidate = crush_msr_descend(
+				input, workspace, bucket,
+				curstep->arg2, tryno, local_tryno,
+				stride_index);
+			if (child_bucket_candidate == CRUSH_ITEM_NONE)
+				break;
+
+			/*
+			 * candidate is valid if:
+			 * - we already chose it for this stride
+			 * - it hasn't been chosen for any stride
+			 */
+			if (crush_msr_valid_candidate(
+				    workspace, current_stepno,
+				    /* collision on [start_index, end_index) */
+				    start_index, end_index,
+				    /* ...unless in [stride_start, stride_end) */
+				    stride_start, stride_end,
+				    child_bucket_candidate)) {
+				found = 1;
+				break;
+			}
+		}
+
+		/*
+		 * failed to find non-colliding choice after
+		 * msr_collision_tries attempts
+		 */
+		if (!found)
+			continue;
+
+		if (curstep->arg2 == 0 /* leaf */) {
+			if (stride_length != 1 ||
+			    current_stepno + 1 != end_stepno) {
+				/*
+				 * Either condition above implies that there's
+				 * another step after a choosemsr step for the
+				 * leaf type, rule is malformed, bail
+				 */
+				continue;
+			}
+			if (child_bucket_candidate < 0)
+				continue;
+			if (is_out(input->map, input->weights,
+				   input->weight_len,
+				   child_bucket_candidate, input->map_input)) {
+				dprintk(" %s: item %d out\n",
+					__func__, child_bucket_candidate);
+				/*
+				 * crush_msr_do_rule will try again,
+				 * msr_descents permitting
+				 */
+				continue;
+			}
+			/* for collision detection */
+			pushed = crush_msr_push_used(
+				workspace, current_stepno,
+				stride_start, stride_end,
+				child_bucket_candidate);
+			/* stride_length == 1, can't already be there */
+			if (!pushed)
+				continue;
+			/* final output, ordering depends on the rule type */
+			crush_msr_emit_result(output, input->rule->mask.type,
+					      stride_start,
+					      child_bucket_candidate);
+			mapped++;
+		} else /* not leaf */ {
+			const struct crush_bucket *child_bucket;
+			unsigned int child_mapped;
+
+			if (current_stepno + 1 >= end_stepno) {
+				/*
+				 * Type isn't leaf, rule is malformed since
+				 * there isn't another step
+				 */
+				continue;
+			}
+			/* descent hit a device before reaching the type */
+			child_bucket = crush_get_bucket(input->map,
+							child_bucket_candidate);
+			if (!child_bucket)
+				continue;
+			child_mapped = crush_msr_choose(
+				input, workspace, output,
+				child_bucket,
+				/* total_descendants for recursive call */
+				stride_length,
+				/* populates [stride_start, stride_end) */
+				stride_start, stride_end,
+				/* next step */
+				current_stepno + 1, end_stepno,
+				tryno);
+			pushed = crush_msr_push_used(
+				workspace, current_stepno,
+				stride_start, stride_end,
+				child_bucket_candidate);
+			/*
+			 * pushed may be false if we already chose this bucket
+			 * for this stride.  If so, child_mapped must have been
+			 * != 0 at the time, so we still retain it
+			 */
+			if (pushed && child_mapped == 0) {
+				/*
+				 * no child mapped, and we didn't choose it
+				 * before
+				 */
+				undo[stride_start] = child_bucket_candidate;
+			} else {
+				mapped += child_mapped;
+			}
+		}
+	}
+
+	/* pop unused buckets */
+	for (stride_start = start_index; stride_start < end_index;
+	     stride_start = stride_end) {
+		stride_end = stride_start +
+			min(stride_length, end_index - stride_start);
+		if (undo[stride_start] != CRUSH_ITEM_UNDEF)
+			crush_msr_pop_used(workspace, current_stepno,
+					   stride_start, stride_end,
+					   undo[stride_start]);
+	}
+
+	return mapped;
+}
+
+/**
+ * crush_msr_do_rule - calculate a mapping with the given input and msr rule
+ * @map: the crush_map
+ * @rule: the rule, of type CRUSH_RULE_TYPE_MSR_FIRSTN or _MSR_INDEP
+ * @map_input: hash input
+ * @result: pointer to result vector
+ * @result_max: maximum result size
+ * @weight: weight vector (for map leaves)
+ * @weight_max: size of weight vector
+ * @cwin: pointer to at least crush_work_size() bytes of memory
+ * @choose_args: weights and ids for each known bucket
+ *
+ * MSR rules retry the full descent when it hits an out OSD, which
+ * allows mapping several OSDs per failure domain while still remapping
+ * to another failure domain if needed.  They *must* be structured as a
+ * (possibly empty) prefix of config steps (CRUSH_RULE_SET_MSR_*)
+ * followed by a sequence of EMIT blocks each comprised of a TAKE step,
+ * a sequence of CHOOSE_MSR steps, and ended by an EMIT step.  The rule
+ * type determines whether the mapping is FIRSTN or INDEP.
+ *
+ * Conventional rules need 3 vectors of size result_max for working
+ * space.  MSR rules need 2 * N vectors where N is the number of
+ * CHOOSE_MSR steps in the longest EMIT block: one per step to retain
+ * the choices made as part of each descent and one per step for
+ * crush_msr_choose()'s undo list.
+ */
+static int crush_msr_do_rule(const struct crush_map *map,
+			     const struct crush_rule *rule,
+			     int map_input, int *result, int result_max,
+			     const __u32 *weight, int weight_max,
+			     void *cwin,
+			     const struct crush_choose_arg *choose_args)
+{
+	unsigned int msr_descents = map->msr_descents;
+	unsigned int msr_collision_tries = map->msr_collision_tries;
+	unsigned int start_stepno = crush_msr_scan_config_steps(
+		rule->steps, rule->len,
+		&msr_descents, &msr_collision_tries);
+	struct crush_msr_input input = {
+		.map = map,
+		.rule = rule,
+		.result_max = result_max,
+		.weight_len = weight_max,
+		.weights = weight,
+		.map_input = map_input,
+		.choose_args = choose_args,
+		.msr_descents = msr_descents,
+		.msr_collision_tries = msr_collision_tries
+	};
+	struct crush_msr_output output = {
+		.result_len = result_max,
+		.returned_so_far = 0,
+		.out = result
+	};
+	unsigned int start_index = 0;
+	unsigned int i;
+
+	if (result_max <= 0)
+		return 0;
+
+	for (i = 0; i < output.result_len; ++i)
+		output.out[i] = CRUSH_ITEM_NONE;
+
+	while (start_stepno < rule->len) {
+		unsigned int emit_stepno, total_children;
+		unsigned int tries_so_far, end_index, return_limit_for_block;
+		const struct crush_rule_step *take_step;
+		const struct crush_bucket *root_bucket;
+		unsigned int num_steps;
+		int *vecs = cwin + map->working_size;
+
+		if (crush_msr_scan_next(rule, input.result_max,
+					start_stepno, &total_children,
+					&emit_stepno) != 0) {
+			/* invalid rule */
+			dprintk("crush_msr_scan_returned -1\n");
+			return 0;
+		}
+
+		take_step = &rule->steps[start_stepno];
+		root_bucket = crush_get_bucket(map, take_step->arg1);
+		if (!root_bucket) {
+			dprintk("bad take value %d\n", take_step->arg1);
+			return 0;
+		}
+
+		++start_stepno;
+		num_steps = emit_stepno - start_stepno;
+		if (!num_steps || num_steps > CRUSH_MSR_MAX_CHOOSE_STEPS) {
+			dprintk("bad number of choose steps %d\n", num_steps);
+			return 0;
+		}
+
+		{
+			struct crush_msr_workspace workspace = {
+				.start_stepno = start_stepno,
+				.end_stepno = emit_stepno,
+				.result_len = result_max,
+				.crush_work = cwin,
+				.step_vecs = vecs,
+				.undo_vecs = vecs + num_steps * result_max
+			};
+
+			crush_msr_clear_workspace(&workspace);
+
+			tries_so_far = 0;
+			end_index = min(start_index + total_children,
+					input.result_max);
+			return_limit_for_block = output.returned_so_far +
+				(end_index - start_index);
+			while (tries_so_far < input.msr_descents &&
+			       output.returned_so_far <
+			       return_limit_for_block) {
+				crush_msr_choose(&input, &workspace, &output,
+						 root_bucket,
+						 total_children,
+						 start_index, end_index,
+						 start_stepno, emit_stepno,
+						 tries_so_far);
+				dprintk("returned_so_far: %d\n",
+					output.returned_so_far);
+				++tries_so_far;
+			}
+		}
+		start_index = end_index;
+		start_stepno = emit_stepno + 1;
+	}
+
+	if (rule->mask.type == CRUSH_RULE_TYPE_MSR_FIRSTN)
+		return output.returned_so_far;
+	else
+		return input.result_max;
+}
+
+static int rule_type_is_msr(int type)
+{
+	return type == CRUSH_RULE_TYPE_MSR_FIRSTN ||
+	       type == CRUSH_RULE_TYPE_MSR_INDEP;
+}
+
+/*
+ * Returns the amount of workspace that will need to be used for a
+ * given combination of crush_map and result_max.
+ */
+size_t crush_work_size(const struct crush_map *map, int result_max)
+{
+	unsigned int out_vecs = 3; /* normal do_rule needs 3 outvecs */
+	__u32 ruleno;
+
+	for (ruleno = 0; ruleno < map->max_rules; ++ruleno) {
+		const struct crush_rule *rule = map->rules[ruleno];
+		unsigned int rule_max_msr_steps;
+
+		if (!rule || !rule_type_is_msr(rule->mask.type))
+			continue;
+		/*
+		 * we ignore the return value because rule_max_msr_steps
+		 * will be populated with the longest step sequence before
+		 * hitting the error
+		 */
+		(void)crush_msr_scan_rule(rule, result_max,
+					  &rule_max_msr_steps);
+		rule_max_msr_steps = min_t(unsigned int, rule_max_msr_steps,
+					   CRUSH_MSR_MAX_CHOOSE_STEPS);
+		/* a step vector and an undo vector per step */
+		out_vecs = max(2 * rule_max_msr_steps, out_vecs);
+	}
+	return map->working_size + result_max * out_vecs * sizeof(__u32);
+}
+
+/**
+ * crush_do_rule - calculate a mapping with the given input and rule
+ * @map: the crush_map
+ * @ruleno: the rule id
+ * @x: hash input
+ * @result: pointer to result vector
+ * @result_max: maximum result size
+ * @weight: weight vector (for map leaves)
+ * @weight_max: size of weight vector
+ * @cwin: pointer to at least crush_work_size() bytes of memory
+ * @choose_args: weights and ids for each known bucket
+ */
+int crush_do_rule(const struct crush_map *map,
+		  int ruleno, int x, int *result, int result_max,
+		  const __u32 *weight, int weight_max,
+		  void *cwin, const struct crush_choose_arg *choose_args)
+{
+	const struct crush_rule *rule;
+
+	if ((__u32)ruleno >= map->max_rules) {
+		dprintk(" bad ruleno %d\n", ruleno);
+		return 0;
+	}
+
+	rule = map->rules[ruleno];
+	if (rule_type_is_msr(rule->mask.type))
+		return crush_msr_do_rule(map, rule, x, result, result_max,
+					 weight, weight_max, cwin,
+					 choose_args);
+
+	return crush_do_rule_no_retry(map, ruleno, x, result, result_max,
+				      weight, weight_max, cwin, choose_args);
+}

-- 
Git-155)

