/**
 * This tests the helpers of the coverage browser that group, tone and describe the coverage data.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		// Code coverage is BoxLang only, nothing to test on other engines
		if ( !structKeyExists( server, "boxlang" ) ) {
			return;
		}

		describe( "Coverage browser", function(){
			beforeEach( function(){
				variables.browser = new system.coverage.browser.CodeBrowser( { "good" : 85, "bad" : 50 } );
				variables.data    = queryNew(
					"filePath,relativeFilePath,numCoveredLines,numExecutableLines,percCoverage,compileError",
					"varchar,varchar,integer,integer,double,varchar"
				);
				addRow( "Root.bx", 9, 10, 0.9 );
				addRow( "models/User.bx", 5, 10, 0.5 );
				addRow( "models/Cart.bx", 7, 10, 0.7 );
				addRow( "models/deep/Item.bx", 0, 10, 0 );
			} );

			it( "fills in missing thresholds", function(){
				var model = new system.coverage.browser.CodeBrowser( {} );

				expect( model.percentToTone( 85 ) ).toBe( "good" );
				expect( model.percentToTone( 50 ) ).toBe( "bad" );
			} );

			it( "tones a percentage with the thresholds", function(){
				expect( browser.percentToTone( 100 ) ).toBe( "good" );
				expect( browser.percentToTone( 85 ) ).toBe( "good" );
				expect( browser.percentToTone( 84.9 ) ).toBe( "mid" );
				expect( browser.percentToTone( 50.1 ) ).toBe( "mid" );
				expect( browser.percentToTone( 50 ) ).toBe( "bad" );
				expect( browser.percentToTone( 0 ) ).toBe( "bad" );
			} );

			it( "uses custom thresholds", function(){
				var model = new system.coverage.browser.CodeBrowser( { "good" : 95, "bad" : 80 } );

				expect( model.percentToTone( 90 ) ).toBe( "mid" );
				expect( model.percentToTone( 80 ) ).toBe( "bad" );
			} );

			it( "counts files by tone", function(){
				expect( browser.toneCounts( data ) ).toBe( { "good" : 1, "mid" : 1, "bad" : 2 } );
			} );

			it( "groups files by folder with the root first and a roll up for each folder", function(){
				var groups = browser.groupByFolder( data );

				expect( groups.map( ( g ) => g.folder ) ).toBe( [ ".", "models", "models/deep" ] );
				expect( groups[ 2 ].covered ).toBe( 12 );
				expect( groups[ 2 ].valid ).toBe( 20 );
				expect( groups[ 2 ].percent ).toBe( 60 );
				expect( groups[ 2 ].tone ).toBe( "mid" );
			} );

			it( "sorts the files of a folder with the lowest coverage first", function(){
				var files = browser.groupByFolder( data )[ 2 ].files;

				expect( files.map( ( f ) => f.name ) ).toBe( [ "User.bx", "Cart.bx" ] );
			} );

			it( "picks the highlight language from the extension", function(){
				expect( browser.languageFor( "a/B.bx" ) ).toBe( "boxlang" );
				expect( browser.languageFor( "a/B.bxm" ) ).toBe( "boxlang" );
				expect( browser.languageFor( "a/B.cfc" ) ).toBe( "cfscript" );
			} );

			it( "describes line hits as line and hit pairs", function(){
				var pairs = deserializeJSON( browser.lineHitsFor( { "3" : 2, "7" : 0 } ) );

				expect( pairs ).toHaveLength( 2 );
				expect( pairs.map( ( p ) => p[ 1 ] & ":" & p[ 2 ] ).sort( "text" ) ).toBe( [ "3:2", "7:0" ] );
			} );

			it( "keeps closing script tags from breaking out of an inline script", function(){
				expect( browser.scriptSafe( '["</script>"]' ) ).notToInclude( "</script>" );
			} );

			it( "generates a self contained index and a page for each file", function(){
				var out = getTempDirectory() & "tb-cov-#createUUID()#/";
				var src = getTempDirectory() & "tb-cov-src-#createUUID()#/";
				directoryCreate( src & "models", true, true );
				fileWrite( src & "models/User.bx", "x = 1" & chr( 10 ) & "y = 2" );

				var qry = queryNew(
					"filePath,relativeFilePath,numLines,numCoveredLines,numExecutableLines,percCoverage,lineData,compileError",
					"varchar,varchar,integer,integer,integer,double,object,varchar"
				);
				queryAddRow(
					qry,
					{
						"filePath"           : src & "models/User.bx",
						"relativeFilePath"   : "models/User.bx",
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
					browser.generateBrowser( qry, stats, out );
					var index = fileRead( out & "index.html" );
					var page  = fileRead( out & "models/User.bx.html" );

					expect( index ).toInclude( "Project coverage" );
					expect( index ).toInclude( "50%" );
					expect( index ).notToInclude( "<link " );
					expect( index ).notToInclude( "<script src=" );
					expect( page ).toInclude( "../index.html" );
					expect( page ).toInclude( "Next missed line" );
				} finally {
					directoryDelete( out, true );
					directoryDelete( src, true );
				}
			} );
		} );
	}

	private function addRow(
		required string path,
		required numeric covered,
		required numeric executable,
		required numeric percent
	){
		queryAddRow(
			variables.data,
			{
				"filePath"           : arguments.path,
				"relativeFilePath"   : arguments.path,
				"numCoveredLines"    : arguments.covered,
				"numExecutableLines" : arguments.executable,
				"percCoverage"       : arguments.percent,
				"compileError"       : ""
			}
		);
	}

}
