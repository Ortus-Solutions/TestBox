/**
 * This tests the LCOV coverage file generator.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		// Code coverage is BoxLang only, nothing to test on other engines
		if ( !structKeyExists( server, "boxlang" ) ) {
			return;
		}

		describe( "LCOV generator", function(){
			beforeEach( function(){
				variables.coverage = queryNew( "filePath,lineData", "varchar,object" );
				var calcLines      = { "2" : 3, "5" : 0 };
				addRow( "/src/Calc.bx", calcLines );
				var otherLines = { "1" : 1 };
				addRow( "/src/Other.bx", otherLines );
				variables.lcov = new system.coverage.lcov.Lcov();
			} );

			it( "writes one record per file", function(){
				var lines = listToArray( lcov.generate( variables.coverage ), chr( 10 ) );

				expect( lines ).toInclude( "SF:/src/Calc.bx" );
				expect( lines ).toInclude( "SF:/src/Other.bx" );
				expect( arrayFilter( lines, ( l ) => l == "end_of_record" ) ).toHaveLength( 2 );
			} );

			it( "writes hits per line and the line totals", function(){
				var lines = listToArray( lcov.generate( variables.coverage ), chr( 10 ) );

				expect( lines ).toInclude( "DA:2,3" );
				expect( lines ).toInclude( "DA:5,0" );
				expect( lines ).toInclude( "LF:2" );
				expect( lines ).toInclude( "LH:1" );
			} );

			it( "returns only a trailing newline when there is no coverage data", function(){
				var empty = queryNew( "filePath,lineData", "varchar,object" );

				expect( lcov.generate( empty ) ).toBe( chr( 10 ) );
			} );

			it( "writes the file to the output path, creating its folder", function(){
				var folder = getTempDirectory() & "lcov-" & createUUID();
				var target = folder & "/nested/lcov.info";
				try {
					lcov.generate( variables.coverage, target );

					expect( fileRead( target ) ).toInclude( "SF:/src/Calc.bx" );
				} finally {
					if ( directoryExists( folder ) ) {
						directoryDelete( folder, true );
					}
				}
			} );
		} );
	}

	/**
	 * Add a file row to the coverage query
	 */
	private function addRow( path, lines ){
		var q = variables.coverage;
		queryAddRow( q );
		querySetCell( q, "filePath", path );
		querySetCell( q, "lineData", lines );
	}

}
