package com.example.handbook.library;

import java.io.IOException;
import java.nio.file.*;
import java.util.*;

public class LibraryCatalog {
    public record Book(String isbn, String title, int copies) implements Comparable<Book> {
        public Book {
            Objects.requireNonNull(isbn);
            Objects.requireNonNull(title);
            if (copies < 0) throw new IllegalArgumentException("copies < 0");
        }
        @Override public int compareTo(Book o) { return this.title.compareTo(o.title); }
    }

    private final Map<String, Book> byIsbn = new HashMap<>();

    public void addBook(Book book) {
        byIsbn.merge(book.isbn(), book, (oldB, newB) ->
                new Book(oldB.isbn(), oldB.title(), oldB.copies() + newB.copies()));
    }

    public Book borrow(String isbn) {
        Book b = byIsbn.get(isbn);
        if (b == null) throw new NoSuchElementException("Unknown ISBN: " + isbn);
        if (b.copies() == 0) throw new IllegalStateException("Out of stock: " + isbn);
        Book updated = new Book(b.isbn(), b.title(), b.copies() - 1);
        byIsbn.put(isbn, updated);
        return updated;
    }

    public NavigableSet<Book> listSortedByTitle() {
        return new TreeSet<>(byIsbn.values());
    }

    public void exportCsv(Path target) throws IOException {
        List<String> lines = byIsbn.values().stream()
                .sorted()
                .map(b -> b.isbn() + "," + b.title() + "," + b.copies())
                .toList();
        Files.write(target, lines);
    }
}
