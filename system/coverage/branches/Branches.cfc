/**
 * Vendored from lucee-coverage (https://github.com/xdecock/lucee-coverage, cfml/Branches.cfc), same author. Keep the two in step.
 *
 * How often each arm of a file's decisions ran, from the decisions of Decisions.cfc and the hits Lucee recorded per
 * statement offset (the "offsets" of a measured file, see Coverage.cfc). See docs/branch-coverage-design.md.
 */
component {

	/**
	 *              kind, line
	 *              reached  times the decision was reached (-1 when it cannot be known)
	 *              arms     array of {label, hits, measurable, exact}; exact is false when hits can count a statement that ran
	 *                       several times for one entry into the arm (see Decisions.cfc): the arm did run, but nothing is
	 *                       derived from its count. An arm that is not measurable has no statement to count (an empty arm),
	 *                       or a count that depends on one
	 *              covered  measurable arms that ran
	 *              total    measurable arms
	 *
	 * @decisions result of Decisions.find()
	 * @hits      struct: statement offset -> times it ran (every logged statement is in there, with 0 when it never ran)
	 *
	 * @return array, one per decision and in the same order, of structs:
	 */
	array function count( required array decisions, required struct hits ){
		var counted = [];
		for ( var decision in arguments.decisions ) {
			var reached = -1;
			if ( has( decision, "offset" ) ) {
				// An offset Lucee does not log is not 0 hits: how often the decision was reached is then unknown.
				reached = structKeyExists( arguments.hits, decision.offset ) ? arguments.hits[ decision.offset ] : -1;
			} else if ( decision.parent > 0 ) {
				// An else if is reached when its parent was and the parent's first arm did not run.
				var parent = counted[ decision.parent ];
				if ( parent.reached >= 0 && parent.arms[ 1 ].exact ) {
					reached = max( 0, parent.reached - parent.arms[ 1 ].hits );
				}
			}
			var arms    = [];
			var covered = 0;
			var total   = 0;
			for ( var arm in decision.arms ) {
				var count = -1;
				if ( has( arm, "offset" ) ) {
					count = armHits( arguments.hits, arm.offset );
				} else if ( arm.implicit && reached >= 0 && arrayLen( arms ) && arms[ 1 ].exact ) {
					// The else of an if without else block: reached, and the first arm did not run.
					count = max( 0, reached - arms[ 1 ].hits );
				}
				var measurable = count >= 0;
				arms.append( {
					"label"      : arm.label,
					"hits"       : measurable ? count : 0,
					"measurable" : measurable,
					"exact"      : measurable && arm.exact
				} );
				if ( measurable ) {
					total++;
					if ( count > 0 ) {
						covered++;
					}
				}
			}
			counted.append( {
				"kind"    : decision.kind,
				"line"    : decision.line,
				"reached" : reached,
				"arms"    : arms,
				"covered" : covered,
				"total"   : total
			} );
		}
		return counted;
	}

	/** A key with a value: with full null support a key can exist and hold null (see Decisions.cfc). */
	private boolean function has( required struct node, required string key ){
		return structKeyExists( arguments.node, arguments.key ) && !isNull( arguments.node[ arguments.key ] );
	}

	private numeric function armHits( required struct hits, required numeric offset ){
		return arguments.hits[ arguments.offset ] ?: 0;
	}

}
