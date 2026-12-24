/**
 * This tests that the coverage browser pages are generated on the CFML engines, not only on BoxLang.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		if ( !structKeyExists( server, "boxlang" ) && !structKeyExists( server, "lucee" ) ) {
			return;
		}

		describe( "Coverage browser pages", function(){
			it( "generates the page of a file with its source", function(){
				var out = getTempDirectory() & "tb-cov-#createUUID()#/";
				var src = getTempDirectory() & "tb-cov-src-#createUUID()#/";
				directoryCreate( src );
				fileWrite( src & "User.cfc", "x = 1" & chr( 10 ) & "y = 2" );

				var qry = queryNew(
					"filePath,relativeFilePath,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
					"varchar,varchar,integer,integer,integer,double,object,varchar"
				);
				addRow(
					qry,
					{
						"filePath"           : src & "User.cfc",
						"relativeFilePath"   : "User.cfc",
						"numLines"           : 2,
						"numCoveredLines"    : 1,
						"numExecutableLines" : 2,
						"percCoverage"       : 0.5,
						"lineData"           : { "1" : 3, "2" : 0 },
						"compileError"       : ""
					}
				);
				var stats = {
					"numFiles"             : 1,
					"percTotalCoverage"    : 0.5,
					"totalCoveredLines"    : 1,
					"totalExecutableLines" : 2
				};

				try {
					new system.coverage.browser.CodeBrowser( { "good" : 85, "bad" : 50 } ).generateBrowser(
						qry,
						stats,
						out
					);

					var page = fileRead( out & "User.cfc.html" );
					expect( page ).toInclude( "x = 1" );
					expect( page ).toInclude( "y = 2" );
				} finally {
					directoryDelete( out, true );
					directoryDelete( src, true );
				}
			} );
		} );
	}

	/**
	 * Add one row from a struct, cell by cell: Lucee 5 reads a struct value in queryAddRow( query, struct ) as more than one cell
	 */
	private function addRow( required query qry, required struct row ){
		queryAddRow( arguments.qry );
		for ( var column in arguments.row ) {
			querySetCell( arguments.qry, column, arguments.row[ column ] );
		}
	}

}
