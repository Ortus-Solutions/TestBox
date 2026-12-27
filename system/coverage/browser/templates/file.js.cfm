<script>
(function () {
	var box = document.getElementById( "cv-code" )
	var hits = {}
	CV.hits.forEach( function ( p ) { hits[ p[ 0 ] ] = p[ 1 ] } )
	// Lines where only some of the statements ran: [ line, statements, notRun ]
	var partial = {}
	var partialList = CV.partial || []
	partialList.forEach( function ( p ) { partial[ p[ 0 ] ] = p } )
	var branches = {}
	CV.branches.forEach( function ( b ) { branches[ b[ 0 ] ] = b } )
	// Inline, only the decisions that have an arm that never ran: a few groups, then a "+N more" that opens the details
	var MAX_INLINE = 2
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

	var allBranches = false
	// How a kind of decision is written: the operator for the ones inside an expression
	var KIND = { and : "&&", or : "||", elvis : "?:", ternary : "? :" }
	function kindName( k ) { return KIND[ k ] || k }
	// A chip per arm; the hit count is only shown in the details
	function chip( label, hits, withCount ) {
		return '<span class="arm ' + ( hits ? "ok" : "no" ) + '">' + esc( label + ( withCount ? " " + hits + "x" : "" ) ) + "</span>"
	}
	// The decisions of a line: [ kind, reached, [ [ label, hits ], ... ] ]. A provider that sent none gets one per kind.
	function decisionsOf( b ) {
		if ( b[ 4 ] ) return b[ 4 ]
		var byKind = {}, list = []
		b[ 3 ].forEach( function ( a ) {
			if ( !byKind[ a[ 0 ] ] ) { byKind[ a[ 0 ] ] = [ a[ 0 ], -1, [] ]; list.push( byKind[ a[ 0 ] ] ) }
			byKind[ a[ 0 ] ][ 2 ].push( [ a[ 1 ], a[ 2 ] ] )
		} )
		return list
	}
	// The decision's name, then what never ran. A decision nothing reached has no arm to blame: it says so once.
	function inlineGroup( d ) {
		if ( d[ 3 ] && d[ 3 ].length ) return ""
		var missed = d[ 2 ].filter( function ( a ) { return !a[ 1 ] } )
		if ( !missed.length ) return ""
		var what = d[ 1 ] === 0 ? '<span class="arm no">not reached</span>' : missed.map( function ( a ) { return chip( a[ 0 ], 0, false ) } ).join( "" )
		return '<span class="dec"><b>' + esc( kindName( d[ 0 ] ) ) + "</b>" + what + "</span>"
	}
	// The details: a row per decision with every arm, what never ran first
	function detailRow( d ) {
		var arms = d[ 2 ].slice().sort( function ( x, y ) { return ( x[ 1 ] > 0 ) - ( y[ 1 ] > 0 ) } )
		var note = d[ 1 ] >= 0 ? '<small>reached ' + d[ 1 ] + "x</small>" : ""
		return '<div class="cv-dec"><b>' + esc( kindName( d[ 0 ] ) ) + "</b>" + arms.map( function ( a ) { return chip( a[ 0 ], a[ 1 ], true ) } ).join( "" ) + note + "</div>"
	}

	// The parts of an expression that a decision tells about (an operand of && or ||, both results of a ternary), underlined
	// where they are in the line: green when they were evaluated, red and wavy when they never were. A part inside another
	// one (the right side of a && inside an ||) is underlined lower, so that each keeps its line.
	var spansByLine = {}
	function column( text, n ) {
		if ( CV.offsetUnit !== "codepoint" ) return n
		var i = 0
		for ( ; n > 0 && i < text.length; n-- ) i += text.charCodeAt( i ) >= 0xD800 && text.charCodeAt( i ) <= 0xDBFF ? 2 : 1
		return i
	}
	// A decision with underlined parts belongs to the line where its first part is, which is not always the line of the
	// statement (a ternary three lines down in a call): that line gets the n/m badge and the details of what it holds.
	var ownDecisions = {}
	Object.keys( branches ).forEach( function ( n ) {
		decisionsOf( branches[ n ] ).forEach( function ( d ) {
			var parts = d[ 3 ] || []
			var anchor = parts.length ? Math.min.apply( null, parts.map( function ( sp ) { return sp[ 0 ] } ) ) : +n
			ownDecisions[ anchor ] = ownDecisions[ anchor ] || []
			ownDecisions[ anchor ].push( d )
			parts.forEach( function ( sp ) {
				for ( var l = sp[ 0 ]; l <= sp[ 2 ]; l++ ) {
					var text = CV.source[ l - 1 ] || ""
					var one = sp[ 0 ] === sp[ 2 ]
					// A line of a multi-line part that holds only a comment is not underlined: the part still includes it
					if ( !one && /^\s*(\/\/.*|\/\*.*\*\/|<!---.*--->)\s*$/.test( text ) ) continue
					// The columns of a provider that counts code points (RustCFML) become positions in the line: an emoji is two of its units
					var from = l === sp[ 0 ] ? column( text, sp[ 1 ] - 1 ) : 0
					var to = l === sp[ 2 ] ? column( text, sp[ 3 ] - 1 ) : text.length
					// The parser gives no position to the names after a dot (local.thisSuite ends at "local"): follow the chain in the source
					while ( to > from && /\s/.test( text.charAt( to - 1 ) ) ) to--
					if ( l === sp[ 2 ] ) for ( var chain; ( chain = /^\??\.[A-Za-z_$][\w$]*/.exec( text.slice( to ) ) ); ) to += chain[ 0 ].length
					while ( from < to && /\s/.test( text.charAt( from ) ) ) from++
					// A bracket the part does not own (the one that closes the call it is an argument of) and a ; or , after it are not part of it
					for ( var again = true; again && to > from; ) {
						var last = text.charAt( to - 1 ), part = text.slice( from, to )
						again = false
						if ( /[;,\s]/.test( last ) || ( one && last === ")" && part.split( ")" ).length > part.split( "(" ).length ) || ( one && last === "]" && part.split( "]" ).length > part.split( "[" ).length ) ) { to--; again = true }
					}
					while ( one && from < to && text.charAt( from ) === "(" && text.slice( from, to ).split( "(" ).length > text.slice( from, to ).split( ")" ).length ) from++
					// The columns count a tab once, the displayed line has each tab as four spaces
					function shown( i ) { return i + 3 * ( text.slice( 0, i ).split( "\t" ).length - 1 ) }
					if ( to > from ) ( spansByLine[ l ] = spansByLine[ l ] || [] ).push( { from : shown( from ), to : shown( to ), hits : sp[ 4 ], arm : sp[ 5 ] || "" } )
				}
			} )
		} )
	} )
	function textNodes( el ) {
		var found = [], w = document.createTreeWalker( el, NodeFilter.SHOW_TEXT )
		while ( w.nextNode() ) found.push( w.currentNode )
		return found
	}
	function underline( code, segs ) {
		// the outer ones first, so that the inner ones are wrapped inside them
		var ordered = segs.slice().sort( function ( a, b ) { return ( b.to - b.from ) - ( a.to - a.from ) || a.from - b.from } )
		ordered.forEach( function ( sg ) {
			var depth = segs.filter( function ( o ) { return o !== sg && o.from <= sg.from && o.to >= sg.to && ( o.to - o.from ) > ( sg.to - sg.from ) } ).length
			var pos = 0
			textNodes( code ).forEach( function ( node ) {
				var len = node.nodeValue.length, a = Math.max( sg.from - pos, 0 ), b = Math.min( sg.to - pos, len )
				pos += len
				if ( a >= b ) return
				var mid = a > 0 ? node.splitText( a ) : node
				if ( b - a < mid.nodeValue.length ) mid.splitText( b - a )
				var wrap = document.createElement( "span" )
				wrap.className = "rc " + ( sg.hits ? "rc-ok" : "rc-no" ) + " rc-d" + Math.min( depth, 3 )
				wrap.title = ( sg.arm ? "the " + sg.arm + " arm, " : "" ) + ( sg.hits ? "evaluated " + sg.hits + "x" : "never evaluated" )
				mid.parentNode.insertBefore( wrap, mid )
				wrap.appendChild( mid )
			} )
		} )
	}

	var misses = []
	var at = -1
	function render() {
	var out = ""
	CV.source.forEach( function ( _, i ) {
		var n = i + 1
		var h = hits[ n ]
		var state = h === undefined ? "n" : ( h > 0 ? "hit" : "miss" )
		var decisions = ownDecisions[ n ]
		var badge = "<s></s>"
		var tail = "", panel = ""
		if ( partial[ n ] && h > 0 ) {
			// The line counts as covered because its first statement ran: say that some of the others did not
			var pl = partial[ n ]
			state += " partial"
			// Put together from several batches, which statements ran is not known
			if ( pl[ 3 ] ) tail += '<span class="dec"><span class="arm no" title="No single batch ran the whole line: different batches may have run different statements">not all run in one batch</span></span>'
			else tail += '<span class="dec"><span class="arm no" title="' + pl[ 2 ] + " of the " + pl[ 1 ] + ' statements that start on this line never ran, such as the body of a closure that was not called">' + pl[ 2 ] + " of " + pl[ 1 ] + " statements never ran</span></span>"
		}
		if ( decisions ) {
			var total = 0, covered = 0
			decisions.forEach( function ( d ) { d[ 2 ].forEach( function ( a ) { total++; if ( a[ 1 ] ) covered++ } ) } )
			var full = covered === total
			var b = [ n, covered, total ]
			badge = '<s class="cv-br ' + ( full ? "cv-br--full" : "cv-br--part" ) + '" data-arms="' + n + '" title="Show the branches of this line">' + b[ 1 ] + "/" + b[ 2 ] + "</s>"
			if ( !full ) state += " partial"
			var groups = decisions.map( inlineGroup ).filter( function ( g ) { return g } )
			tail += groups.slice( 0, MAX_INLINE ).join( "" )
			if ( groups.length > MAX_INLINE ) tail += '<button type="button" class="arm more" data-arms="' + n + '">+' + ( groups.length - MAX_INLINE ) + " more</button>"
			panel = '<div class="cv-arms" id="A' + n + '"' + ( allBranches ? "" : " hidden" ) + ">" + decisions.map( detailRow ).join( "" ) + "</div>"
		}
		out += '<div class="cv-l ' + state + '" id="L' + n + '"><i>' + n + "</i><u>" + ( h === undefined ? "" : h + "x" ) + "</u>" + badge + "<code>" + ( lines[ i ] || " " ) + tail + "</code></div>" + panel
	} )
	box.innerHTML = out
	Object.keys( spansByLine ).forEach( function ( l ) {
		var code = document.querySelector( "#L" + l + " code" )
		if ( code ) underline( code, spansByLine[ l ] )
	} )
	misses = [].slice.call( document.querySelectorAll( ".cv-l.miss" ) )
	at = -1
	}
	render()

	// Click the n/m badge or a "+N more" chip to list every arm of the decision under its line
	box.addEventListener( "click", function ( e ) {
		var t = e.target.closest( "[data-arms]" )
		if ( !t ) return
		var panel = document.getElementById( "A" + t.getAttribute( "data-arms" ) )
		if ( panel ) panel.hidden = !panel.hidden
	} )
	// Switch between "only what never ran" and "every arm" at the end of the decision lines
	var toggle = document.getElementById( "cv-branches" )
	if ( toggle ) toggle.addEventListener( "click", function () {
		allBranches = !allBranches
		toggle.classList.toggle( "active", allBranches )
		toggle.setAttribute( "aria-pressed", allBranches )
		render()
	} )

	// Jump between the lines that never ran: button or the N key, shift+N goes back
	var next = document.getElementById( "cv-next" )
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
