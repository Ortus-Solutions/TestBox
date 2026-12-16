<script>
(function () {
	var box = document.getElementById( "cv-code" )
	var hits = {}
	CV.hits.forEach( function ( p ) { hits[ p[ 0 ] ] = p[ 1 ] } )
	var grammar = Prism.languages[ CV.lang ] || Prism.languages.clike
	var esc = Prism.util.encode

	// Highlight the whole file once so strings and block comments keep their color across
	// lines, then cut the token stream into one html string per line.
	var lines = [ "" ]
	function emit( text, classes ) {
		text.split( "\n" ).forEach( function ( part, i ) {
			if ( i > 0 ) lines.push( "" )
			if ( !part.length ) return
			var html = esc( part ).replace( /\t/g, "    " )
			lines[ lines.length - 1 ] += classes ? '<span class="token ' + classes + '">' + html + "</span>" : html
		} )
	}
	function walk( tokens, inherited ) {
		tokens.forEach( function ( t ) {
			if ( typeof t === "string" ) return emit( t, inherited )
			var cls = ( inherited ? inherited + " " : "" ) + t.type + ( t.alias ? " " + [].concat( t.alias ).join( " " ) : "" )
			if ( Array.isArray( t.content ) ) walk( t.content, cls )
			else if ( typeof t.content === "string" ) emit( t.content, cls )
			else walk( [ t.content ], cls )
		} )
	}
	walk( Prism.tokenize( CV.source.join( "\n" ), grammar ), "" )

	var out = ""
	CV.source.forEach( function ( _, i ) {
		var n = i + 1
		var h = hits[ n ]
		var state = h === undefined ? "n" : ( h > 0 ? "hit" : "miss" )
		out += '<div class="cv-l ' + state + '" id="L' + n + '"><i>' + n + "</i><u>" + ( h === undefined ? "" : h + "x" ) + "</u><code>" + ( lines[ i ] || " " ) + "</code></div>"
	} )
	box.innerHTML = out

	// Jump between the lines that never ran: button or the N key, shift+N goes back
	var next = document.getElementById( "cv-next" )
	var misses = [].slice.call( document.querySelectorAll( ".cv-l.miss" ) )
	var at = -1
	function jump( step ) {
		if ( !misses.length ) return
		misses.forEach( function ( m ) { m.classList.remove( "focus" ) } )
		at = ( at + step + misses.length ) % misses.length
		misses[ at ].classList.add( "focus" )
		misses[ at ].scrollIntoView( { block: "center", behavior: "smooth" } )
		history.replaceState( null, "", "#" + misses[ at ].id )
	}
	if ( next ) next.addEventListener( "click", function () { jump( 1 ) } )
	document.addEventListener( "keydown", function ( e ) {
		if ( e.metaKey || e.ctrlKey || e.altKey ) return
		if ( e.key === "n" ) jump( 1 )
		if ( e.key === "N" ) jump( -1 )
	} )
	// A link to #L42 lands on that line
	var m = /^#L(\d+)$/.exec( location.hash )
	if ( m ) {
		var el = document.getElementById( "L" + m[ 1 ] )
		if ( el ) { el.classList.add( "focus" ); el.scrollIntoView( { block: "center" } ) }
	}
})()
</script>
