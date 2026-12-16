/**
 * This tests the Cobertura coverage XML generator.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		// Code coverage is BoxLang only, nothing to test on other engines
		if ( !structKeyExists( server, "boxlang" ) ) {
			return;
		}

		describe( "Cobertura XML generator", function(){
			beforeEach( function(){
				variables.coverage = newCoverage();
				var calcLines      = { "2" : 3, "5" : 0 };
				addRow( "Calc.bx", calcLines );
				var modelLines = { "1" : 1, "2" : 1 };
				addRow( "models/User.bx", modelLines );
				variables.cobertura = new system.coverage.cobertura.Cobertura();
				variables.cobertura.setSourceRoot( "/src" );
			} );

			it( "builds the overall rates and counts", function(){
				var doc = xmlParse( cobertura.generateXML( variables.coverage ) );

				expect( doc.coverage.XMLAttributes[ "lines-covered" ] ).toBe( 3 );
				expect( doc.coverage.XMLAttributes[ "lines-valid" ] ).toBe( 4 );
				expect( doc.coverage.XMLAttributes[ "line-rate" ] ).toBe( 0.75 );
				expect( doc.coverage.sources.source.XMLText ).toBe( "/src" );
			} );

			it( "groups the files into packages by folder", function(){
				var doc = xmlParse( cobertura.generateXML( variables.coverage ) );

				expect( arrayLen( doc.coverage.packages.package ) ).toBe( 2 );
				expect( doc.coverage.packages.package[ 1 ].XMLAttributes.name ).toBe( "." );
				expect( doc.coverage.packages.package[ 2 ].XMLAttributes.name ).toBe( "models" );
			} );

			it( "writes a line entry with hits for every executable line", function(){
				var doc   = xmlParse( cobertura.generateXML( variables.coverage ) );
				var class = doc.coverage.packages.package[ 1 ].classes.class;
				var lines = class.lines.line;

				expect( class.XMLAttributes.filename ).toBe( "Calc.bx" );
				expect( arrayLen( lines ) ).toBe( 2 );
				expect( lines[ 1 ].XMLAttributes.number ).toBe( 2 );
				expect( lines[ 1 ].XMLAttributes.hits ).toBe( 3 );
				expect( lines[ 2 ].XMLAttributes.number ).toBe( 5 );
				expect( lines[ 2 ].XMLAttributes.hits ).toBe( 0 );
			} );

			it( "builds an empty document when there is no coverage data", function(){
				var empty = newCoverage();
				var doc   = xmlParse( cobertura.generateXML( empty ) );

				expect( doc.coverage.XMLAttributes[ "lines-valid" ] ).toBe( 0 );
				expect( structKeyExists( doc.coverage.packages, "package" ) ).toBeFalse();
			} );

			it( "writes the XML to the output path, creating its folder", function(){
				var folder = getTempDirectory() & "cobertura-" & createUUID();
				var target = folder & "/nested/cobertura.xml";
				try {
					cobertura.generateXML( variables.coverage, target );

					var doc = xmlParse( fileRead( target ) );
					expect( arrayLen( doc.coverage.packages.package ) ).toBe( 2 );
				} finally {
					if ( directoryExists( folder ) ) {
						directoryDelete( folder, true );
					}
				}
			} );
		} );
	}

	/**
	 * An empty coverage query with the columns the coverage service produces
	 */
	private function newCoverage(){
		var columns = "filePath,relativeFilePath,lineData,numCoveredLines,numExecutableLines,percCoverage";
		var types   = "varchar,varchar,object,integer,integer,double";
		return queryNew( columns, types );
	}

	/**
	 * Add a file row, working out its totals from the lines
	 */
	private function addRow( path, lines ){
		var total   = structCount( lines );
		var covered = 0;
		for ( var line in lines ) {
			if ( lines[ line ] > 0 ) {
				covered = covered + 1;
			}
		}

		var perc = covered / total;
		var q    = variables.coverage;
		queryAddRow( q );
		querySetCell( q, "filePath", "/src/" & path );
		querySetCell( q, "relativeFilePath", path );
		querySetCell( q, "lineData", lines );
		querySetCell( q, "numCoveredLines", covered );
		querySetCell( q, "numExecutableLines", total );
		querySetCell( q, "percCoverage", perc );
	}

}
