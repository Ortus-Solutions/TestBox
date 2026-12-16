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
			directoryCreate( getDirectoryFromPath( arguments.outputPath ), true, true );
			fileWrite( arguments.outputPath, lcov );
		}

		return lcov;
	}

	/**
	 * The LCOV record for one file: its path, a DA entry for every executable line, then the totals
	 */
	private array function getRecord( required row ){
		var lineNumbers = structKeyArray( arguments.row.lineData );
		var linesHit    = 0;
		var record      = [ "TN:", "SF:#arguments.row.filePath#" ];

		arraySort( lineNumbers, "numeric" );
		for ( var lineNumber in lineNumbers ) {
			var value = arguments.row.lineData[ lineNumber ];
			var hits  = value > 0 ? int( value ) : 0;
			arrayAppend( record, "DA:#lineNumber#,#hits#" );
			if ( hits ) {
				linesHit = linesHit + 1;
			}
		}

		arrayAppend( record, "LF:#arrayLen( lineNumbers )#" );
		arrayAppend( record, "LH:#linesHit#" );
		arrayAppend( record, "end_of_record" );

		return record;
	}

}
