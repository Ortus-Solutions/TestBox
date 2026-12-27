/**
 * ********************************************************************************
 * Copyright Ortus Solutions, Corp
 * www.ortussolutions.com
 * ********************************************************************************
 * I turn a query of coverage data into an LCOV tracefile, the coverage format read by most CI coverage
 * reporters and code quality services.
 */
component accessors=true {

	function init(){
		return this;
	}

	/**
	 *
	 * @qryCoverageData A query object containing coverage data
	 * @outputPath      Full path to write the LCOV file to
	 *
	 * @return generated LCOV string
	 */
	string function generate( required query qryCoverageData, string outputPath = "" ){
		var out = [];

		for ( var row in arguments.qryCoverageData ) {
			arrayAppend( out, getRecord( row ), true );
		}

		var lcov = arrayToList( out, chr( 10 ) ) & chr( 10 );

		// If there is an output path, write it to a file
		if ( len( arguments.outputPath ) ) {
			makeFolder( arguments.outputPath );
			fileWrite( arguments.outputPath, lcov );
		}

		return lcov;
	}

	/**
	 * Create the folder of a file path, with its parents, when it does not exist yet
	 */
	private function makeFolder( required string filePath ){
		// One argument only: Adobe 2023 takes no more. The parents are created too.
		var folder = getDirectoryFromPath( arguments.filePath );
		if ( len( folder ) && !directoryExists( folder ) ) {
			directoryCreate( folder );
		}
	}

	/**
	 * The LCOV record for one file: its path, a DA entry for every executable line, then the totals
	 */
	private array function getRecord( required row ){
		var lines    = sortedLines( arguments.row.lineData );
		var linesHit = 0;
		var record   = [ "TN:", "SF:#arguments.row.filePath#" ];

		// Branches come first, as lcov writes them: one BRDA per arm, then the totals
		if ( structKeyExists( arguments.row, "branchData" ) && !isNull( arguments.row.branchData ) ) {
			var branchesFound = 0;
			var branchesHit   = 0;
			for ( var branchLine in sortedBranchLines( arguments.row.branchData ) ) {
				var branchNumber = 0;
				for ( var arm in arguments.row.branchData[ branchLine ].arms ) {
					arrayAppend( record, "BRDA:#branchLine#,0,#branchNumber#,#arm.hits#" );
					branchesFound++;
					branchNumber++;
					if ( arm.hits > 0 ) {
						branchesHit++;
					}
				}
			}
			if ( branchesFound ) {
				arrayAppend( record, "BRF:#branchesFound#" );
				arrayAppend( record, "BRH:#branchesHit#" );
			}
		}

		for ( var entry in lines ) {
			arrayAppend( record, "DA:#entry.line#,#entry.hits#" );
			if ( entry.hits ) {
				linesHit = linesHit + 1;
			}
		}

		arrayAppend( record, "LF:#arrayLen( lines )#" );
		arrayAppend( record, "LH:#linesHit#" );
		arrayAppend( record, "end_of_record" );

		return record;
	}

	/**
	 * The line numbers that hold branches, in line order
	 */
	private array function sortedBranchLines( required struct branchData ){
		var branchLines = structKeyArray( arguments.branchData );
		arraySort( branchLines, "numeric" );
		return branchLines;
	}

	/**
	 * The lines of a file as an array of { line, hits } in line order
	 */
	private array function sortedLines( required lineData ){
		var lines = [];

		for ( var lineNumber in arguments.lineData ) {
			var value = arguments.lineData[ lineNumber ];
			var hits  = value > 0 ? int( value ) : 0;
			var entry = { line : val( lineNumber ), hits : hits };
			arrayAppend( lines, entry );
		}
		arraySort( lines, function( a, b ){
			return sgn( a.line - b.line );
		} );

		return lines;
	}

}
