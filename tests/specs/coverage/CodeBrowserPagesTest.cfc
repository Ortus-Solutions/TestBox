/**
 * This tests that every page of the coverage browser shows the source of its own file.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		describe( "Coverage browser pages", function(){
			it( "show the source of their own file when many pages are generated", function(){
				var out   = getTempDirectory() & "tb-cov-#createUUID()#/";
				var src   = getTempDirectory() & "tb-cov-src-#createUUID()#/";
				var count = 24;
				directoryCreate( src );

				var qry = queryNew(
					"filePath,relativeFilePath,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
					"varchar,varchar,integer,integer,integer,double,object,varchar"
				);
				for ( var i = 1; i <= count; i++ ) {
					fileWrite( src & "File#i#.cfc", "marker#i# = #i#" );
					addRow(
						qry,
						{
							"filePath"           : src & "File#i#.cfc",
							"relativeFilePath"   : "File#i#.cfc",
							"numLines"           : 1,
							"numCoveredLines"    : 1,
							"numExecutableLines" : 1,
							"percCoverage"       : 1,
							"lineData"           : { "1" : 1 },
							"compileError"       : ""
						}
					);
				}
				var stats = {
					"numFiles"             : count,
					// Low on purpose, while every file is fully covered: the index and the pages have different tones
					"percTotalCoverage"    : 0.1,
					"totalCoveredLines"    : count,
					"totalExecutableLines" : count
				};

				try {
					new system.coverage.browser.CodeBrowser( { "good" : 85, "bad" : 50 } ).generateBrowser(
						qry,
						stats,
						out
					);

					for ( var i = 1; i <= count; i++ ) {
						var page = fileRead( out & "File#i#.cfc.html" );
						expect( page ).toInclude( "marker#i# = #i#", "File#i#.cfc shows its own source" );
						expect( page ).toInclude( "File#i#.cfc" );
						expect( page ).toInclude(
							"cv-hero cv-good",
							"File#i#.cfc has its own tone, not the index one"
						);
					}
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
