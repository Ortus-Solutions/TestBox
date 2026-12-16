/**
 * This tests the SonarQube generic coverage XML generator.
 */
component extends="testbox.system.BaseSpec" {

	function run(){
		// Code coverage is BoxLang only, nothing to test on other engines
		if ( !structKeyExists( server, "boxlang" ) ) {
			return;
		}

		describe( "SonarQube XML generator", function(){
			beforeEach( function(){
				variables.coverage = queryNew( "filePath,lineData", "varchar,object" );
				var calcLines      = { "2" : 3, "5" : 0 };
				addRow( "/src/Calc.bx", calcLines );
				var otherLines = { "1" : 1 };
				addRow( "/src/Other.bx", otherLines );
				variables.sonarQube = new system.coverage.sonarQube.SonarQube();
			} );

			it( "builds a coverage document with one file node per row", function(){
				var doc = xmlParse( sonarQube.generateXML( variables.coverage ) );

				expect( doc.coverage.XMLAttributes.version ).toBe( 1 );
				expect( arrayLen( doc.coverage.file ) ).toBe( 2 );
				expect( doc.coverage.file[ 1 ].XMLAttributes.path ).toBe( "/src/Calc.bx" );
				expect( doc.coverage.file[ 2 ].XMLAttributes.path ).toBe( "/src/Other.bx" );
			} );

			it( "marks each line as covered or not by its run count", function(){
				var doc   = xmlParse( sonarQube.generateXML( variables.coverage ) );
				var lines = doc.coverage.file[ 1 ].lineToCover;

				expect( arrayLen( lines ) ).toBe( 2 );
				for ( var line in lines ) {
					if ( line.XMLAttributes.lineNumber == 2 ) {
						expect( line.XMLAttributes.covered ).toBe( "true" );
					} else {
						expect( line.XMLAttributes.covered ).toBe( "false" );
					}
				}
			} );

			it( "builds an empty coverage document when there is no coverage data", function(){
				var empty = queryNew( "filePath,lineData", "varchar,object" );
				var doc   = xmlParse( sonarQube.generateXML( empty ) );

				expect( doc.coverage.XMLAttributes.version ).toBe( 1 );
				expect( structKeyExists( doc.coverage, "file" ) ).toBeFalse();
			} );

			it( "writes the XML to the output path when one is given", function(){
				var target = getTempFile( getTempDirectory(), "sonar" );
				try {
					sonarQube.generateXML( variables.coverage, target );

					var doc = xmlParse( fileRead( target ) );
					expect( arrayLen( doc.coverage.file ) ).toBe( 2 );
				} finally {
					if ( fileExists( target ) ) {
						fileDelete( target );
					}
				}
			} );

			it( "can format the XML for readability", function(){
				sonarQube.setFormatXML( true );

				var xml = sonarQube.generateXML( variables.coverage );

				expect( xml ).toInclude( "lineToCover" );
				expect( arrayLen( xmlParse( xml ).coverage.file ) ).toBe( 2 );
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
